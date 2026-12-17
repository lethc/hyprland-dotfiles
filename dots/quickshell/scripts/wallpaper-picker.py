#!/usr/bin/env python3
"""Lists and applies the wallpapers of the wallpaper picker.

  wallpaper-picker.py list  [--root DIR]
      JSON with the folder, the wallpaper shown now and every image, each with
      its mode (light or dark, from the folder it lives in) and its group.
  wallpaper-picker.py apply PATH [--root DIR]
      Sets PATH as the wallpaper, the same way the universal search does.
  wallpaper-picker.py random [--mode all|light|dark] [--root DIR]
      Sets a random image other than the one shown now, as the picker's Random
      button does, and prints its path.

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
ROOT = Path(os.environ.get('WALLPAPER_PICKER_ROOT') or HOME / 'Pictures/wallpapers/Wallpapers')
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
    """The mode comes from the nearest light or dark folder; the group from
    any folder above those (Yeagerists)."""
    parts = path.relative_to(root).parts[:-1]
    mode = next((part.lower() for part in reversed(parts) if part.lower() in MODES), '')
    rest = [part for part in parts if part.lower() not in MODES]
    return mode, rest[0] if rest else ''


def listing(root):
    items = []
    for folder, names, files in os.walk(root):
        names[:] = sorted(name for name in names if not name.startswith('.'))
        for name in sorted(files, key=str.casefold):
            path = Path(folder) / name
            if name.startswith('.') or not path.is_file() or not is_image(path):
                continue
            mode, group = classify(path, root)
            items.append({'path': str(path), 'name': path.stem if path.suffix.lower() in IMAGES else name, 'mode': mode, 'group': group})
    items.sort(key=lambda item: (item['name'].casefold(), item['path']))
    return items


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


def pick(items, current, mode='all'):
    """A random image of the mode asked for, other than the current one."""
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
        command.add_argument('--root', type=Path, default=ROOT)
        if name == 'apply':
            command.add_argument('path')
        if name == 'random':
            command.add_argument('--mode', choices=('all',) + MODES, default='all')
    args = parser.parse_args(argv)
    try:
        if args.command == 'list':
            if not args.root.is_dir():
                raise ValueError(f'No wallpaper folder: {args.root}')
            print(json.dumps({'root': str(args.root), 'current': current_wallpaper(), 'items': listing(args.root)}, ensure_ascii=False))
        elif args.command == 'random':
            if not args.root.is_dir():
                raise ValueError(f'No wallpaper folder: {args.root}')
            chosen = pick(listing(args.root), current_wallpaper(), args.mode)
            apply(chosen, args.root)
            print(chosen)
        else:
            apply(args.path, args.root)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f'Wallpaper error: {error}', file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
