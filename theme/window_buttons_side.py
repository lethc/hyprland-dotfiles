"""Which side of the title bar holds the window buttons (close, minimize, maximize).

Settings stores the choice in quickshell/state/hyprland.json as windowButtonsSide:
  "right" (the default)  minimize, maximize, close at the right edge
  "left"                 close, minimize, maximize at the left edge, like macOS
The same colours are used on both sides. Hyprbars reads the choice in
config/plugin/bar.lua, GTK 3 and 4 through gtk-decoration-layout, and Gecko (Zen,
Firefox) follows the GTK layout when it starts.

Run it without arguments to make the system match the saved choice.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess

SIDES = ('right', 'left')
DEFAULT = 'right'
# gtk-decoration-layout: what is left of the colon sits at the left edge.
LAYOUTS = {'right': ':minimize,maximize,close', 'left': 'close,minimize,maximize:'}


def state_path():
    config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home()/'.config')
    return config/'quickshell'/'state'/'hyprland.json'


def generated_dir():
    state = Path(os.environ.get('XDG_STATE_HOME') or Path.home()/'.local/state')
    return state/'hypr-theme'/'generated'


def side(path=None):
    """The saved side; anything unreadable or unknown means the default."""
    try:
        value = json.loads(Path(path or state_path()).read_text()).get('windowButtonsSide')
    except (OSError, ValueError, AttributeError):
        return DEFAULT
    return value if value in SIDES else DEFAULT


def layout(chosen=None):
    return LAYOUTS[chosen if chosen in SIDES else side()]


def rewrite_settings(chosen=None, directory=None):
    """Put the layout into the generated GTK settings.ini files without a full re-render."""
    wanted = 'gtk-decoration-layout=' + layout(chosen)
    for version in (3, 4):
        target = Path(directory or generated_dir())/f'gtk{version}-settings.ini'
        try:
            lines = target.read_text().splitlines()
        except OSError:
            continue
        lines = [wanted if line.startswith('gtk-decoration-layout=') else line for line in lines]
        if wanted not in lines:
            lines.append(wanted)
        temporary = target.with_name(target.name + '.new')
        temporary.write_text('\n'.join(lines) + '\n')
        temporary.replace(target)


def apply(chosen=None):
    chosen = chosen if chosen in SIDES else side()
    rewrite_settings(chosen)
    # GTK 4 and libadwaita prefer gsettings over settings.ini.
    if shutil.which('gsettings'):
        subprocess.run(['gsettings', 'set', 'org.gnome.desktop.wm.preferences', 'button-layout', layout(chosen)],
                       check=False, timeout=10)
    # Hyprbars adds its buttons when the config loads.
    if os.environ.get('HYPRLAND_INSTANCE_SIGNATURE') and shutil.which('hyprctl'):
        subprocess.run(['hyprctl', 'reload', 'config-only'], check=False, timeout=20, stdout=subprocess.DEVNULL)


if __name__ == '__main__':
    apply()
