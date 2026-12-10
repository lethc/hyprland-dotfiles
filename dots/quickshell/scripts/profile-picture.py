#!/usr/bin/env python3
"""The account's profile picture (~/.face) for the Settings window.

status | choose TITLE FILTER_NAME | set PATH | clear
Prints one JSON object describing the picture the lock screen will show.
"""
import json
import os
from pathlib import Path
import subprocess
import sys

# The lock screen decides which picture wins; ask it instead of repeating that.
sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'lock'))
import lock  # noqa: E402

SIZE = 512


def face() -> Path:
    return Path.home() / '.face'


def status(error: str = '') -> dict:
    current = next((path for path in lock.profile_pictures() if path.is_file()), None)
    shown = current or lock.HERE / 'avatar.png'
    return {'path': str(shown), 'stamp': str(shown.stat().st_mtime_ns), 'custom': current is not None,
            'removable': face().is_file(), 'error': error}


def keep_previous() -> None:
    """Nothing is deleted: the picture being replaced or removed stays as ~/.face.bak."""
    if face().is_file() or face().is_symlink():
        face().replace(face().with_name('.face.bak'))


def set_picture(source: str) -> dict:
    temporary = face().with_name(f'.face.{os.getpid()}.tmp')
    try:
        from PIL import Image, ImageOps

        with Image.open(source) as image:
            upright = ImageOps.exif_transpose(image)
            side = min(SIZE, *upright.size)
            ImageOps.fit(upright.convert('RGBA'), (side, side)).save(temporary, 'PNG')
    except Exception:  # noqa: BLE001 - whatever the file is, it is not a usable picture
        temporary.unlink(missing_ok=True)
        return status('unreadable')
    keep_previous()
    temporary.replace(face())
    return status()


def choose(title: str, filter_name: str) -> dict:
    patterns = ' '.join(f'*.{kind} *.{kind.upper()}' for kind in ('png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif'))
    try:
        result = subprocess.run(['zenity', '--file-selection', f'--title={title}',
                                 f'--file-filter={filter_name} | {patterns}'],
                                capture_output=True, text=True)
    except OSError:
        return status('zenity')
    chosen = result.stdout.rstrip('\n')
    # A closed or cancelled dialog changes nothing.
    return set_picture(chosen) if result.returncode == 0 and chosen else status()


def main(argv: list[str]) -> dict:
    command, args = (argv[0], argv[1:]) if argv else ('status', [])
    if command == 'choose' and len(args) == 2:
        return choose(*args)
    if command == 'set' and len(args) == 1:
        return set_picture(args[0])
    if command == 'clear':
        keep_previous()
    return status()


if __name__ == '__main__':
    print(json.dumps(main(sys.argv[1:])))
