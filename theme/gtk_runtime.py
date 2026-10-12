"""Keep KDE's GTK writer separate from the shared GTK palette.

KDED 6 still stores module autoload settings in kded5rc. KDE's gtkconfig
module removes and recreates gtk.css when updating colors, destroying file
symlinks. Its independent colorreload GTK3 module only reads colors.css.

References:
https://github.com/KDE/kded/blob/master/src/kded.cpp
https://github.com/KDE/kde-gtk-config/blob/master/kded/config_editor/custom_css.cpp
"""
from __future__ import annotations

import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile

GTK_THEME_ALIASES = ('RoseMidnight-A', 'RoseMidnight-B')


def ensure_theme_aliases(base: Path, data_home: Path | None = None) -> list[str]:
    """Register two stable names for the same clean GTK theme directories."""
    if not (base / 'gtk-3.0/gtk.css').is_file():
        return ['GTK refresh: the complete RoseMidnight theme base is unavailable']
    if data_home is None:
        data_home = Path(os.environ.get('XDG_DATA_HOME', str(Path.home() / '.local/share')))
    themes = data_home / 'themes'
    try:
        themes.mkdir(parents=True, exist_ok=True)
        for name in GTK_THEME_ALIASES:
            path = themes / name
            if path.is_symlink() and path.resolve() == base.resolve():
                continue
            if os.path.lexists(path):
                return [f'GTK refresh: {path} belongs to another theme; it was preserved']
            with tempfile.TemporaryDirectory(prefix='.gtk-theme-', dir=themes) as directory:
                pending = Path(directory) / name
                pending.symlink_to(base.resolve(), target_is_directory=True)
                os.replace(pending, path)
    except OSError as error:
        return [f'GTK refresh: could not register theme names: {error}']
    return []


def next_theme_name(current: str | None) -> str:
    """A different valid name produces one genuine GTK theme notification."""
    return GTK_THEME_ALIASES[1] if current == GTK_THEME_ALIASES[0] else GTK_THEME_ALIASES[0]


def refresh_theme_name(base: Path, previous: str | None = None) -> tuple[str, list[str]]:
    warnings = ensure_theme_aliases(base)
    if warnings:
        return 'RoseMidnight', warnings
    current = previous
    if shutil.which('gsettings'):
        try:
            result = subprocess.run(
                ['gsettings', 'get', 'org.gnome.desktop.interface', 'gtk-theme'],
                text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=4)
            if result.returncode:
                warnings.append('GTK refresh: cannot read the current GTK theme name')
            else:
                value = result.stdout.strip()
                current = next((name for name in GTK_THEME_ALIASES if value == repr(name)), None)
        except (OSError, subprocess.TimeoutExpired) as error:
            warnings.append(f'GTK refresh: cannot read the current GTK theme name: {error}')
    return next_theme_name(current), warnings


def disabled_kded_config(text: str) -> str:
    """Change only gtkconfig's autoload entry, preserving other settings."""
    section = re.search(r"(?m)^\[Module-gtkconfig\][ \t]*\r?$", text)
    if section is None:
        prefix = text if not text or text.endswith("\n") else text + "\n"
        if prefix and not prefix.endswith("\n\n"):
            prefix += "\n"
        return prefix + "[Module-gtkconfig]\nautoload=false\n"
    next_section = re.search(r"(?m)^\[", text[section.end():])
    end = section.end() + next_section.start() if next_section else len(text)
    body = text[section.end():end]
    if re.search(r"(?m)^[ \t]*autoload[ \t]*=", body):
        body = re.sub(r"(?m)^([ \t]*autoload[ \t]*=)[^\r\n]*(\r?)$",
                      r"\g<1>false\g<2>", body)
    else:
        if not body.endswith("\n"):
            body += "\n"
        body += "autoload=false\n"
    return text[:section.end()] + body + text[end:]


def disable_kde_gtk_autoload(home: Path | None = None) -> list[str]:
    """Persist ownership isolation without resetting unrelated KDE modules."""
    home = Path.home() if home is None else Path(home)
    config_home = Path(os.environ.get("XDG_CONFIG_HOME", str(home / ".config")))
    path = config_home / "kded5rc"
    if path.is_symlink():
        path = path.resolve()
    temporary = None
    try:
        old = path.read_text(encoding="utf-8") if path.exists() else ""
        new = disabled_kded_config(old)
        if new == old:
            return []
        mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
        path.parent.mkdir(parents=True, exist_ok=True)
        descriptor, temporary = tempfile.mkstemp(prefix=".kded-gtk-", dir=path.parent)
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            os.fchmod(stream.fileno(), mode)
            stream.write(new)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
        temporary = None
        return []
    except OSError as error:
        return [f"GTK ownership: cannot disable KDE gtkconfig autoload: {error}"]
    finally:
        if temporary is not None:
            Path(temporary).unlink(missing_ok=True)


def unload_kde_gtk_sync() -> list[str]:
    """Unload only an already running GTK writer, without activating KDED."""
    if not shutil.which("gdbus"):
        return ["GTK ownership: gdbus is unavailable; cannot check KDE gtkconfig"]

    def call(destination: str, object_path: str, method: str, *arguments: str) -> str:
        result = subprocess.run(
            ["gdbus", "call", "--session", "--dest", destination,
             "--object-path", object_path, "--method", method, *arguments],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=4,
        )
        if result.returncode:
            raise RuntimeError((result.stderr or result.stdout).strip()[:240])
        return result.stdout.strip()

    try:
        for version in (6, 5):
            service = f"org.kde.kded{version}"
            owned = call("org.freedesktop.DBus", "/org/freedesktop/DBus",
                         "org.freedesktop.DBus.NameHasOwner", service)
            if owned != "(true,)":
                continue
            call(service, "/kded", service + ".setModuleAutoloading", "gtkconfig", "false")
            loaded = call(service, "/kded", service + ".loadedModules")
            if not re.search(r"['\"]gtkconfig['\"]", loaded):
                continue
            call(service, "/kded", service + ".unloadModule", "gtkconfig")
            loaded = call(service, "/kded", service + ".loadedModules")
            if re.search(r"['\"]gtkconfig['\"]", loaded):
                return [f"GTK ownership: {service} could not unload gtkconfig"]
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        return [f"GTK ownership: could not isolate KDE gtkconfig: {error}"]
    return []


def isolate_kde_gtk(home: Path | None = None, runtime: bool = True) -> list[str]:
    """Call before applying Qt colors so KDE cannot rewrite the GTK theme."""
    warnings = disable_kde_gtk_autoload(home)
    if runtime:
        warnings.extend(unload_kde_gtk_sync())
    return warnings
