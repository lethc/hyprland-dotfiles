"""Show the pointer's busy animation while the desktop colours are being applied.

Applying a palette takes a few seconds (icons, GTK/Qt, terminals...). For that time the cursor is
switched to a generated theme in which every shape is the current theme's `progress` (the arrow with
a spinner), through `hyprctl setcursor`; the real theme comes back when the work ends. A marker
file records the theme to restore, so a manager that was killed half-way does not leave the busy
cursor behind: the next one puts the real theme back.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

THEME = 'HyprBusy'
MARKER = '.hypr-theme-generated'
# The busy animation, in order of preference.
BUSY_SHAPES = ('progress', 'wait', 'left_ptr_watch')
# Shape names that should be replaced even when the user's theme does not list them itself.
COMMON_SHAPES = ('left_ptr', 'default', 'arrow', 'text', 'ibeam', 'xterm', 'pointer', 'pointing_hand',
                 'hand1', 'hand2', 'grab', 'grabbing', 'move', 'fleur', 'crosshair', 'cross', 'help',
                 'not-allowed', 'no-drop', 'wait', 'progress', 'left_ptr_watch', 'all-scroll',
                 'n-resize', 's-resize', 'e-resize', 'w-resize', 'ne-resize', 'nw-resize', 'se-resize',
                 'sw-resize', 'ew-resize', 'ns-resize', 'nesw-resize', 'nwse-resize', 'col-resize',
                 'row-resize', 'size_all', 'top_left_arrow', 'context-menu', 'cell', 'copy', 'alias')


def icon_roots():
    home = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share'))
    return [home / 'icons', Path.home() / '.icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]


def icons_home():
    return icon_roots()[0]


def _inherits(directory):
    try:
        for line in (directory / 'index.theme').read_text(errors='replace').splitlines():
            if line.strip().lower().startswith('inherits='):
                return [name.strip() for name in line.split('=', 1)[1].split(',') if name.strip()]
    except OSError:
        pass
    return []


def theme_chain(name, roots=None, limit=8):
    """The theme directory and the ones it inherits from, nearest first."""
    roots = roots or icon_roots()
    chain, queue = [], [name]
    while queue and len(chain) < limit:
        current = queue.pop(0)
        if '/' in current or current in ('.', '..') or any(current == item.name for item in chain):
            continue
        directory = next((root / current for root in roots if (root / current / 'cursors').is_dir()
                          or (root / current / 'index.theme').is_file()), None)
        if directory is None:
            continue
        chain.append(directory)
        queue.extend(_inherits(directory))
    return chain


def busy_shape(chain):
    for shape in BUSY_SHAPES:
        for directory in chain:
            path = directory / 'cursors' / shape
            if path.is_file():
                return path.resolve()
    return None


def build_theme(base, icons=None, roots=None):
    """Create (or reuse) the busy cursor theme for `base`; its name, or None when `base` has no busy shape."""
    chain = theme_chain(base, roots)
    shape = busy_shape(chain)
    if shape is None:
        return None
    icons = icons or icons_home()
    target = icons / THEME
    stamp = f'{base}|{shape}|{shape.stat().st_mtime_ns}'
    try:
        if (target / MARKER).read_text().strip() == stamp:
            return THEME
    except OSError:
        pass
    if (target.exists() or target.is_symlink()) and not (target / MARKER).is_file():
        return None
    names = set(COMMON_SHAPES)
    for directory in chain:
        try:
            names.update(path.name for path in (directory / 'cursors').iterdir())
        except OSError:
            pass
    icons.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix='.hypr-busy-', dir=icons))
    try:
        (staging / 'cursors').mkdir()
        for name in sorted(names):
            (staging / 'cursors' / name).symlink_to(shape)
        (staging / 'index.theme').write_text('[Icon Theme]\nName=Hypr busy\nComment=Every cursor shape as the '
                                             'busy animation; generated, do not edit\nHidden=true\n')
        (staging / MARKER).write_text(stamp + '\n')
        staging.chmod(0o755)
        if target.exists():
            shutil.rmtree(target)
        os.replace(staging, target)
    except BaseException:
        shutil.rmtree(staging, ignore_errors=True)
        raise
    return THEME


def current_cursor(run=subprocess.run):
    """The cursor theme and size in use, from the desktop settings."""
    def get(key):
        try:
            result = run(['gsettings', 'get', 'org.gnome.desktop.interface', key], capture_output=True,
                         text=True, timeout=3)
        except (OSError, subprocess.SubprocessError):
            return None
        return result.stdout.strip().strip("'") if result.returncode == 0 else None
    theme = get('cursor-theme') or os.environ.get('XCURSOR_THEME')
    size = get('cursor-size') or os.environ.get('XCURSOR_SIZE') or '24'
    return (theme, int(size)) if theme and size.isdigit() else (None, None)


def real_cursor():
    """The user's own theme when the settings still name the busy one.

    Hyprland writes the theme it was given into gsettings, so while a busy
    cursor is up the settings say HyprBusy. Treating that as the real cursor
    would "restore" the busy one for good.
    """
    for name in (os.environ.get('XCURSOR_THEME'), *_inherits(Path.home() / '.icons/default')):
        if name and name != THEME:
            return name
    return None


def hyprland_environment():
    """The environment `hyprctl` needs, also for a service that started without it."""
    env = dict(os.environ)
    runtime = Path(env.get('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}'))
    if not env.get('HYPRLAND_INSTANCE_SIGNATURE'):
        instances = sorted((path for path in (runtime / 'hypr').glob('*') if (path / '.socket.sock').exists()),
                           key=lambda path: path.stat().st_mtime, reverse=True)
        if not instances:
            return None
        env['HYPRLAND_INSTANCE_SIGNATURE'] = instances[0].name
    env.setdefault('XDG_RUNTIME_DIR', str(runtime))
    return env


def set_cursor(theme, size, run=subprocess.run):
    env = hyprland_environment()
    if env is None or not shutil.which('hyprctl'):
        return False
    try:
        result = run(['hyprctl', 'setcursor', theme, str(size)], capture_output=True, text=True, timeout=3, env=env)
    except (OSError, subprocess.SubprocessError):
        return False
    return result.returncode == 0


def _alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


class BusyCursor:
    """Context manager (or start/stop) that shows the busy cursor while it is active."""

    def __init__(self, state, enabled=True, run=subprocess.run, icons=None):
        self.marker = Path(state) / 'busy-cursor.json'
        self.enabled = enabled
        self.run = run
        self.icons = icons
        self.active = False

    def recover(self):
        """Put the real cursor back if an earlier manager stopped without doing it."""
        try:
            data = json.loads(self.marker.read_text())
        except (OSError, ValueError):
            return
        if not isinstance(data, dict) or _alive(int(data.get('pid', 0))) and data.get('pid') != os.getpid():
            return
        if isinstance(data.get('theme'), str) and isinstance(data.get('size'), int):
            set_cursor(data['theme'], data['size'], self.run)
        self.marker.unlink(missing_ok=True)

    def start(self):
        if self.active or not self.enabled:
            return
        self.recover()
        if self.marker.exists():
            return  # another manager is working and will restore the cursor itself
        theme, size = current_cursor(self.run)
        if theme == THEME:
            theme = real_cursor()
        if not theme:
            return
        busy = build_theme(theme, self.icons)
        if busy is None:
            return
        self.marker.parent.mkdir(parents=True, exist_ok=True)
        self.marker.write_text(json.dumps({'pid': os.getpid(), 'theme': theme, 'size': size}))
        if set_cursor(busy, size, self.run):
            self.active = True
        else:
            self.marker.unlink(missing_ok=True)

    def stop(self):
        if not self.active:
            return
        self.active = False
        try:
            data = json.loads(self.marker.read_text())
            set_cursor(data['theme'], data['size'], self.run)
        except (OSError, ValueError, KeyError):
            pass
        self.marker.unlink(missing_ok=True)

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.stop()
        return False
