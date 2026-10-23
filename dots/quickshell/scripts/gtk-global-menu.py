#!/usr/bin/env python3
"""Activate GTK global menus by default, or launch one app with its exporter."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DATA = Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share')
APPLICATIONS = DATA / 'applications'
RUNTIME = DATA / 'quickshell/gtk-appmenu'
GLOBAL_RUNTIME = DATA / 'quickshell/gtk-appmenu-global'
BACKUPS = ROOT / 'state/gtk-global-menu'
MARKER = 'X-Quickshell-GtkGlobalMenu=true'
NATIVE_MENUS = {'org.inkscape.Inkscape.desktop'}


def runtime():
    module = GLOBAL_RUNTIME / 'lib/gtk-3.0/modules/libappmenu-gtk-module.so'
    if module.is_file():
        return module, GLOBAL_RUNTIME
    system = Path('/usr/lib/gtk-3.0/modules/libappmenu-gtk-module.so')
    if system.is_file():
        return system, None
    local = RUNTIME / 'usr/lib/gtk-3.0/modules/libappmenu-gtk-module.so'
    if local.is_file():
        return local, RUNTIME
    raise RuntimeError('Falta appmenu-gtk-module. Instálalo con sudo pacman -Syu --needed appmenu-gtk-module.')


def environment(original=None):
    env = dict(os.environ if original is None else original)
    module, local = runtime()
    modules = [m for m in env.get('GTK_MODULES', '').split(':') if m and 'appmenu-gtk-module' not in m]
    env['GTK_MODULES'] = ':'.join(modules + [str(module)])
    env.setdefault('UBUNTU_MENUPROXY', '1')
    if local and local != GLOBAL_RUNTIME:
        lib = str(local / 'usr/lib')
        env['LD_LIBRARY_PATH'] = lib + (':' + env['LD_LIBRARY_PATH'] if env.get('LD_LIBRARY_PATH') else '')
        env['GSETTINGS_SCHEMA_DIR'] = str(local / 'usr/share/glib-2.0/schemas')
    return env


def atomic_write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile('w', dir=path.parent, delete=False) as output:
        output.write(text)
        temporary = Path(output.name)
    temporary.chmod(0o644)
    temporary.replace(path)


def digest(text):
    return hashlib.sha256(text.encode()).hexdigest()


def quote_exec(value):
    if re.fullmatch(r'[a-zA-Z0-9_./:@+-]+', value):
        return value
    # Desktop Entry string escaping precedes Exec's double-quote unescaping.
    escaped = ''.join('\\\\' + c if c in '\\"`$' else c for c in value)
    return '"' + escaped + '"'


def wrap_entry(text):
    prefix = ' '.join(quote_exec(arg) for arg in ['python3', str(Path(__file__).resolve()), 'launch', '--']) + ' '
    lines, main, wrapped = [], False, 0
    for line in text.splitlines():
        if line.startswith('['):
            main = line == '[Desktop Entry]'
            lines.append(line)
            if main:
                lines.append(MARKER)
            continue
        if line.startswith('Exec='):
            line = 'Exec=' + prefix + line[5:]
            wrapped += 1
        elif main and line.startswith('DBusActivatable='):
            line = 'DBusActivatable=false'
        lines.append(line)
    if not wrapped:
        raise RuntimeError('La aplicación no tiene un comando Exec utilizable.')
    return '\n'.join(lines) + '\n'


def desktop_id(value):
    value = value if value.endswith('.desktop') else value + '.desktop'
    if not re.fullmatch(r'[A-Za-z0-9_.+-]+\.desktop', value):
        raise RuntimeError('Identificador .desktop inválido.')
    return value


def source_entry(ident):
    for directory in [str(DATA)] + os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':'):
        path = Path(directory) / 'applications' / ident
        if path.is_file():
            return path
    raise RuntimeError(f'No está instalada la aplicación {ident}.')


def configure_menu_visibility():
    # Let the exporter hide GTK menus while the registrar exists; it restores
    # them automatically when Quickshell/the registrar disappears.
    from gi.repository import Gio
    _, local = runtime()
    source = Gio.SettingsSchemaSource.get_default()
    if local:
        source = Gio.SettingsSchemaSource.new_from_directory(
            str(local / ('usr/share/glib-2.0/schemas' if (local / 'usr').is_dir() else 'share/glib-2.0/schemas')), source, False)
    schema = source.lookup('org.appmenu.gtk-module', True)
    if not schema:
        raise RuntimeError('No se encuentra el esquema de appmenu-gtk-module.')
    settings = Gio.Settings.new_full(schema, None, None)
    if not settings.set_boolean('always-show-inner-menu', False):
        raise RuntimeError('No se pudo activar la ocultación del menú interno de GTK.')
    Gio.Settings.sync()


def enable(ident):
    if ident in NATIVE_MENUS:
        source_entry(ident)
        print(f'{ident} exporta GMenu nativamente; no necesita el módulo GTK.')
        return
    runtime()
    target, backup = APPLICATIONS / ident, BACKUPS / (ident + '.json')
    if target.is_symlink():
        raise RuntimeError(f'Se conserva el enlace personalizado: {target}')
    source = source_entry(ident)
    original = source.read_text()
    if MARKER in original:
        if not backup.is_file():
            raise RuntimeError(f'Se conserva {target}: falta su copia de restauración.')
        print(f'Ya habilitado: {ident}')
        return
    wrapped = wrap_entry(original)
    configure_menu_visibility()
    atomic_write(backup, json.dumps(dict(original=original, existed=target.exists(), enabledHash=digest(wrapped)), ensure_ascii=False, indent=2) + '\n')
    atomic_write(target, wrapped)
    print(f'Habilitado: {ident}. Cierra y vuelve a abrir la aplicación para cargar el módulo.')


def disable(ident):
    target, backup = APPLICATIONS / ident, BACKUPS / (ident + '.json')
    saved = json.loads(backup.read_text())
    if target.is_symlink() or not target.is_file() or digest(target.read_text()) != saved['enabledHash']:
        raise RuntimeError(f'Se conserva {target}: se modificó después de habilitarlo. Copia original en {backup}.')
    if saved['existed']:
        atomic_write(target, saved['original'])
    else:
        target.unlink()
    backup.unlink()
    print(f'Deshabilitado: {ident}')


def configure_global(enable=True):
    from gtk_global_config import configuration, modules_setting
    config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config')
    backup = BACKUPS / 'global.json'
    paths = configuration(Path.home(), config, GLOBAL_RUNTIME)
    if enable:
        for version in ('2', '3'):
            if not (GLOBAL_RUNTIME / f'lib/gtk-{version}.0/modules/libappmenu-gtk-module.so').is_file():
                raise RuntimeError('Ejecuta primero scripts/build-gtk-appmenu.sh.')
        configure_menu_visibility()
    environment_file = config / 'environment.d/80-quickshell-gtk-menu.conf'
    session_file = ROOT / 'config/gtk-global-menu-session.lua'
    module = str(GLOBAL_RUNTIME / 'lib/gtk-3.0/modules/libappmenu-gtk-module.so')
    modules = [x for x in os.environ.get('GTK3_MODULES', '').split(':') if x and x != module]
    modules.append(module)
    environment_text = '# Managed by Quickshell gtk-global-menu.py\nGTK3_MODULES=' + json.dumps(':'.join(modules), ensure_ascii=False) + '\n'
    session_text = ('-- Managed by Quickshell gtk-global-menu.py\n'
                    '-- GTK3_MODULES is specific to GTK 3; keep GTK 2/4 modules separate.\n'
                    'local module = ' + json.dumps(module, ensure_ascii=False) + '\n'
                    'local entries = {}\n'
                    'for entry in string.gmatch(os.getenv("GTK3_MODULES") or "", "[^:]+") do\n'
                    '    if entry ~= module then table.insert(entries, entry) end\n'
                    'end\n'
                    'table.insert(entries, module)\n'
                    'hl.env("GTK3_MODULES", table.concat(entries, ":"))\n')
    managed_path = BACKUPS / 'global-environment.json'
    managed = json.loads(managed_path.read_text()) if managed_path.exists() else {}
    generated = [(environment_file, environment_text), (session_file, session_text)]
    # Refuse to replace manually edited generated session files.
    for path, content in generated:
        previous = managed.get(str(path))
        if path.exists() and (not previous or digest(path.read_text()) != previous['hash']):
            raise RuntimeError(f'Se conserva la configuración modificada: {path}')
    if enable:
        for path, content in generated:
            previous = managed.get(str(path))
            managed[str(path)] = dict(original=previous['original'] if previous else None,
                                      hash=digest(content))
        atomic_write(managed_path, json.dumps(managed, ensure_ascii=False, indent=2) + '\n')
        for path, content in generated:
            atomic_write(path, content)
    else:
        for path, _ in generated:
            if path.exists():
                previous = managed[str(path)]
                if previous['original'] is None:
                    path.unlink()
                else:
                    atomic_write(path, previous['original'])
        if managed_path.exists():
            managed_path.unlink()

    # Prepare all changes before writing, and retain the first original snapshot.
    changes = [(p, modules_setting(p.read_text() if p.exists() else '', m, enable, is2))
               for p, m, is2 in paths]
    if enable and not backup.exists():
        atomic_write(backup, json.dumps({str(p): p.read_text() if p.exists() else None
                                       for p, _, _ in paths}, ensure_ascii=False, indent=2) + '\n')
    for path, content in changes:
        if not path.exists() or content != path.read_text():
            mode = path.stat().st_mode & 0o777 if path.exists() else 0o644
            atomic_write(path, content)
            path.chmod(mode)
    print('Exportador GTK 2/3 ' + ('activado por defecto. Cierra y vuelve a abrir las aplicaciones.' if enable
                                  else 'desactivado; vuelve a iniciar sesión para retirar GTK3_MODULES.'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['launch', 'enable', 'disable', 'enable-global', 'disable-global', 'status'])
    parser.add_argument('arguments', nargs=argparse.REMAINDER)
    options = parser.parse_args()
    args = options.arguments
    if args[:1] == ['--']:
        args = args[1:]
    if options.action == 'launch':
        if not args:
            parser.error('launch requiere un comando después de --')
        # Missing optional exporter must not prevent the app from opening.
        try:
            env = environment()
        except RuntimeError as error:
            print(error, file=sys.stderr)
            env = dict(os.environ)
        os.execvpe(args[0], args, env)
    elif options.action in ('enable-global', 'disable-global'):
        configure_global(options.action == 'enable-global')
    elif options.action == 'status':
        try:
            module, _ = runtime()
        except RuntimeError:
            module = ''
        enabled = sorted(p.name for p in APPLICATIONS.glob('*.desktop') if MARKER in p.read_text(errors='replace'))
        native = []
        for ident in sorted(NATIVE_MENUS):
            try:
                source_entry(ident)
                native.append(ident)
            except RuntimeError:
                pass
        config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config')
        settings = config / 'gtk-3.0/settings.ini'
        global_enabled = settings.is_file() and str(GLOBAL_RUNTIME / 'lib/gtk-3.0/modules/libappmenu-gtk-module.so') in settings.read_text()
        print(json.dumps(dict(module=str(module), globalEnabled=global_enabled, native=native, enabled=enabled), ensure_ascii=False))
    else:
        if not args:
            parser.error('indica al menos un identificador .desktop')
        for ident in args:
            (enable if options.action == 'enable' else disable)(desktop_id(ident))
        if shutil.which('update-desktop-database'):
            import subprocess
            subprocess.run(['update-desktop-database', str(APPLICATIONS)], check=False)


if __name__ == '__main__':
    try:
        main()
    except (OSError, RuntimeError, ValueError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
