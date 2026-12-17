#!/usr/bin/env python3
"""Lists and applies the wallpapers of the wallpaper picker.

  wallpaper-picker.py list  [--root DIR]
      JSON with the folder, the wallpaper shown now and every image under it,
      each with its mode (light or dark, from the folder it lives in).
  wallpaper-picker.py apply PATH [--root DIR]
      Sets PATH as the wallpaper, the same way the universal search does.
  wallpaper-picker.py random [--mode auto|all|light|dark] [--root DIR]
      Sets a random image other than the one shown now, as the picker's Random
      button does, and prints its path. By default (auto) it draws from the
      images of the theme in use, light or dark.
  wallpaper-picker.py folder | choose-folder TITLE | set-folder DIR | reset-folder
      The folder the picker reads, which the Settings window changes. Each
      prints a JSON summary of it. Without --root the commands above use it.

Videos are left out: awww draws still images and GIFs only.
"""
import argparse
import json
import os
import random
import re
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
CONFIG = Path(os.environ.get('XDG_CONFIG_HOME') or HOME / '.config')
DEFAULT_ROOT = HOME / 'Pictures/wallpapers/Wallpapers'
STATE = Path(os.environ.get('WALLPAPER_PICKER_STATE') or Path(__file__).resolve().parents[1] / 'state/wallpaper-picker.json')
SCRIPTS = Path(os.environ.get('WALLPAPER_PICKER_SCRIPTS') or CONFIG / 'hypr/dots/.scripts/utils/wallpaper')
IMAGES = {'.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif'}
VIDEOS = {'.mp4', '.webm', '.mkv', '.mov', '.avi', '.m4v'}
MODES = ('light', 'dark')


def is_image(path):
    suffix = path.suffix.lower()
    if suffix in IMAGES:
        return True
    if suffix in VIDEOS:
        return False
    # A few files have no extension or an odd one: ask the file itself.
    try:
        from PIL import Image
        with Image.open(path):
            return True
    except Exception:
        return False


def classify(path, root):
    """The mode is that of the nearest light or dark folder above the image."""
    parts = path.relative_to(root).parts[:-1]
    return next((part.lower() for part in reversed(parts) if part.lower() in MODES), '')


def listing(root):
    items = []
    for folder, names, files in os.walk(root):
        names[:] = sorted(name for name in names if not name.startswith('.'))
        for name in sorted(files, key=str.casefold):
            path = Path(folder) / name
            if name.startswith('.') or not path.is_file() or not is_image(path):
                continue
            items.append({'path': str(path), 'name': path.stem if path.suffix.lower() in IMAGES else name, 'mode': classify(path, root)})
    items.sort(key=lambda item: (item['name'].casefold(), item['path']))
    return items


def saved_root():
    """The folder chosen in Settings, if there is one."""
    try:
        folder = json.loads(STATE.read_text()).get('folder')
    except (OSError, ValueError, AttributeError):
        return None
    return Path(folder).expanduser() if isinstance(folder, str) and folder else None


def default_root():
    return Path(os.environ.get('WALLPAPER_PICKER_ROOT') or saved_root() or DEFAULT_ROOT)


def store_root(folder):
    """Remembers FOLDER; None goes back to the default one."""
    if folder is None:
        STATE.unlink(missing_ok=True)
        return
    STATE.parent.mkdir(parents=True, exist_ok=True)
    temporary = STATE.with_name(f'{STATE.name}.{os.getpid()}.tmp')
    temporary.write_text(json.dumps({'folder': str(folder)}) + '\n')
    temporary.replace(STATE)


def summary(error=''):
    root = default_root()
    items = listing(root) if root.is_dir() else []
    return {'root': str(root), 'default': str(DEFAULT_ROOT), 'custom': saved_root() is not None, 'exists': root.is_dir(),
            'count': len(items), 'light': sum(item['mode'] == 'light' for item in items),
            'dark': sum(item['mode'] == 'dark' for item in items), 'error': error}


def set_folder(path):
    folder = Path(os.path.abspath(Path(path).expanduser()))
    if not folder.is_dir():
        return summary('missing')
    store_root(None if folder == DEFAULT_ROOT else folder)
    return summary()


def choose_folder(title):
    try:
        result = subprocess.run(['zenity', '--file-selection', '--directory', f'--title={title}', f'--filename={default_root()}/'],
                                capture_output=True, text=True)
    except OSError:
        return summary('zenity')
    chosen = result.stdout.rstrip('\n')
    # A closed or cancelled dialog changes nothing.
    return set_folder(chosen) if result.returncode == 0 and chosen else summary()


def current_wallpaper():
    """The image awww shows now; the saved one if awww cannot say."""
    try:
        out = subprocess.run(['awww', 'query'], capture_output=True, text=True, timeout=3).stdout
        found = re.search(r'image: (/\S.*)$', out, re.M)
        if found:
            return found.group(1).strip()
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        return (SCRIPTS / 'variables/temp/background').read_text().splitlines()[0].strip()
    except (OSError, IndexError):
        return ''


def apply(path, root):
    target = Path(path).resolve()
    if not target.is_file() or root.resolve() not in target.parents:
        raise ValueError('Invalid wallpaper')
    subprocess.run([str(SCRIPTS / 'variables/set_env'), 'background', str(target)], check=True, timeout=3)
    subprocess.run([str(SCRIPTS / 'wallpaper')], check=True, timeout=20, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def theme_mode():
    """light or dark: the mode of the desktop theme in use, '' if unknown."""
    state = Path(os.environ.get('XDG_STATE_HOME') or HOME / '.local/state') / 'hypr-theme/current.json'
    try:
        mode = json.loads(state.read_text()).get('mode')
    except (OSError, ValueError, AttributeError):
        return ''
    return mode if mode in MODES else ''


def pick(items, current, mode='all'):
    """A random image of the mode asked for, other than the current one. The
    mode 'auto' is the theme's, or any image if the theme has none."""
    if mode == 'auto':
        mode = theme_mode()
        if not any(item['mode'] == mode for item in items):
            mode = 'all'
    options = [item for item in items if mode == 'all' or item['mode'] == mode]
    others = [item for item in options if item['path'] != current]
    if not options:
        raise ValueError('No wallpapers to choose from')
    return random.choice(others or options)['path']


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest='command', required=True)
    for name in ('list', 'apply', 'random'):
        command = sub.add_parser(name)
        command.add_argument('--root', type=Path)
        if name == 'apply':
            command.add_argument('path')
        if name == 'random':
            command.add_argument('--mode', choices=('auto', 'all') + MODES, default='auto')
    sub.add_parser('folder')
    sub.add_parser('reset-folder')
    sub.add_parser('choose-folder').add_argument('title')
    sub.add_parser('set-folder').add_argument('path')
    args = parser.parse_args(argv)
    try:
        if args.command == 'folder':
            print(json.dumps(summary()))
        elif args.command == 'reset-folder':
            store_root(None)
            print(json.dumps(summary()))
        elif args.command == 'choose-folder':
            print(json.dumps(choose_folder(args.title)))
        elif args.command == 'set-folder':
            print(json.dumps(set_folder(args.path)))
        else:
            root = args.root or default_root()
            if args.command == 'apply':
                apply(args.path, root)
            else:
                if not root.is_dir():
                    raise ValueError(f'No wallpaper folder: {root}')
                if args.command == 'list':
                    print(json.dumps({'root': str(root), 'current': current_wallpaper(), 'items': listing(root)}, ensure_ascii=False))
                else:
                    chosen = pick(listing(root), current_wallpaper(), args.mode)
                    apply(chosen, root)
                    print(chosen)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f'Wallpaper error: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
