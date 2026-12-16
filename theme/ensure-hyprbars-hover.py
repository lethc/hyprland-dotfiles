"""Load hyprbars stock, or patched with the title-bar options chosen in Settings.

Settings stores each choice in quickshell/state/hyprland.json:
  hyprbarsIndividualHover  hover.patch  only the pointed button shows its symbol
  hyprbarsGlossyButtons    glossy.patch macOS-style buttons with shadow and gloss
With none on (the default) the plugin hyprpm installed stays loaded; otherwise a
copy with just the chosen patches is built and loaded. Run it without arguments
to make the loaded plugin match the saved choices. The per-button hover choice
and the glossy face also reach GTK apps (gtk_window_buttons.py).
"""
import fcntl
import getpass
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tarfile
import tempfile


STOCK_VERSION = '1.0'
FEATURES = {
    'hover': ('hyprbarsIndividualHover', 'hover.patch'),
    'glossy': ('hyprbarsGlossyButtons', 'glossy.patch'),
}


def version_for(features):
    return STOCK_VERSION + '-' + '+'.join(features)


def is_patched(version):
    return version != STOCK_VERSION and version.startswith(STOCK_VERSION + '-')


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=180).strip()


def state_path():
    config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home()/'.config')
    return config/'quickshell'/'state'/'hyprland.json'


def wanted(path=None):
    """The patches the saved state explicitly asks for, in a fixed order."""
    try:
        state = json.loads(Path(path or state_path()).read_text())
        return [name for name, (key, _) in FEATURES.items() if state.get(key) is True]
    except (OSError, ValueError, AttributeError):
        return []


def loaded_hyprbars():
    return next((p for p in json.loads(run('hyprctl', '-j', 'plugin', 'list')) if p['name'] == 'hyprbars'), None)


def stock_library():
    return Path('/var/cache/hyprpm')/getpass.getuser()/'hyprland-plugins/hyprbars.so'


def restore_stock():
    """Swap the patched plugin back for the one hyprpm installed."""
    active = loaded_hyprbars()
    if not active or not is_patched(active['version']):
        return
    cache = Path(os.environ.get('XDG_CACHE_HOME', Path.home()/'.cache'))/'hyprbars-hover'
    marker = cache/'loaded-path'
    patched = Path(marker.read_text()) if marker.exists() else None
    if patched is None:
        raise RuntimeError('No se sabe qué copia parcheada está cargada; reinicia Hyprland.')
    result = run('hyprctl', 'plugin', 'unload', str(patched))
    if result != 'ok':
        raise RuntimeError(result)
    result = run('hyprctl', 'plugin', 'load', str(stock_library()))
    if result != 'ok':
        run('hyprctl', 'plugin', 'load', str(patched))
        raise RuntimeError(result)
    marker.unlink(missing_ok=True)
    run('hyprctl', 'reload')


def main():
    features = wanted()
    if not features:
        restore_stock()
        return
    target = version_for(features)
    source = Path(__file__).with_name('hyprbars-hover')
    cache = Path(os.environ.get('XDG_CACHE_HOME', Path.home()/'.cache'))/'hyprbars-hover'
    cache.mkdir(parents=True, exist_ok=True)
    with (cache/'build.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        version = run('hyprctl', 'version')
        runtime = re.search(r'commit ([0-9a-f]+)', version)
        include = Path(run('pkg-config', '--variable=includedir', 'hyprland') or run('pkg-config', '--variable=prefix', 'hyprland'))
        sdk = re.search(r'#define GIT_COMMIT_HASH\s+"([0-9a-f]+)"', (include/'hyprland/src/version.h').read_text())
        if not runtime or not sdk or runtime[1] != sdk[1]:
            raise RuntimeError('Hyprland y los headers no coinciden; se conserva el plugin cargado.')
        flags = shlex.split(run('pkg-config', '--cflags', 'hyprland', 'pixman-1', 'libdrm', 'libinput', 'libudev', 'wayland-server', 'xkbcommon'))
        fingerprint = hashlib.sha256((source/'source.tar.xz').read_bytes() + b''.join((source/FEATURES[name][1]).read_bytes() for name in features) + target.encode() + version.encode() + repr(flags).encode()).hexdigest()[:16]
        library = cache/('hyprbars-'+fingerprint+'.so')
        if not library.exists():
            with tempfile.TemporaryDirectory(prefix='hyprbars-hover-') as temporary:
                stage = Path(temporary)
                with tarfile.open(source/'source.tar.xz') as package:
                    package.extractall(stage, filter='data')
                for name in features:
                    run('patch', '-d', str(stage), '-p1', '-i', str(source/FEATURES[name][1]))
                main_source = stage/'hyprbars'/'main.cpp'
                original = '"Vaxry", "' + STOCK_VERSION + '"}'
                text = main_source.read_text()
                if original not in text:
                    raise RuntimeError('No se encontró la versión del plugin en main.cpp.')
                main_source.write_text(text.replace(original, '"Vaxry", "' + target + '"}', 1))
                run('g++', '-shared', '-fPIC', '-std=c++23', '-O2', '-fno-gnu-unique',
                    *flags, *(str(stage/'hyprbars'/name) for name in ('main.cpp', 'barDeco.cpp', 'BarPassElement.cpp')),
                    '-o', str(library.with_suffix('.new.so')))
                library.with_suffix('.new.so').replace(library)
        active = loaded_hyprbars()
        marker = cache/'loaded-path'
        previous = Path(marker.read_text()) if active and is_patched(active['version']) and marker.exists() else stock_library()
        if active and active['version'] == target and previous == library:
            return
        if active:
            result = run('hyprctl', 'plugin', 'unload', str(previous))
            if result != 'ok':
                raise RuntimeError(result)
        try:
            result = run('hyprctl', 'plugin', 'load', str(library))
            if result != 'ok':
                raise RuntimeError(result)
        except Exception:
            if active:
                run('hyprctl', 'plugin', 'load', str(previous))
            raise
        marker.write_text(str(library))
        run('hyprctl', 'reload')


def apply_to_gtk():
    """A GTK problem must not undo the title-bar switch that already happened."""
    try:
        import gtk_window_buttons
        features = wanted()
        gtk_window_buttons.apply('hover' in features, glossy='glossy' in features)
    except (OSError, subprocess.SubprocessError) as error:
        print(f'GTK window buttons: {error}', file=sys.stderr)


if __name__ == '__main__':
    main()
    apply_to_gtk()
