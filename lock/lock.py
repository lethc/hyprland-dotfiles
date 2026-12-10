#!/usr/bin/env python3
"""Start hyprlock on the wallpaper shown now, and serve its power button.

Locking must never depend on the decoration: any failure while preparing it is
ignored and hyprlock starts anyway.
"""
import os
from pathlib import Path
import re
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
CONFIRM_SECONDS = 4


def state_dir() -> Path:
    return Path(os.environ.get('XDG_STATE_HOME', Path.home() / '.local/state')) / 'hypr-lock'


def wallpapers() -> dict[str, Path]:
    """The image awww shows on each monitor."""
    try:
        output = subprocess.run(['awww', 'query'], capture_output=True, text=True,
                                timeout=2, check=True).stdout
    except (OSError, subprocess.SubprocessError):
        return {}
    found = re.findall(r'^[^:\n]*: ([\w.-]+): .*currently displaying: image: (.+)$', output, re.M)
    return {monitor: Path(image.strip()) for monitor, image in found if Path(image.strip()).is_file()}


def avatar() -> Path:
    for path in (Path.home() / '.face', Path.home() / '.face.icon'):
        if path.is_file():
            return path
    return HERE / 'avatar.png'


def link(directory: Path, name: str, target: Path) -> Path:
    """A link with a plain name: hyprlang would misread '#' or '$' in a file name."""
    path = directory / (name + target.suffix.lower())
    temporary = directory / f'.{name}.{os.getpid()}'
    temporary.symlink_to(target)
    temporary.replace(path)
    return path


def prepare() -> Path:
    directory = state_dir()
    directory.mkdir(parents=True, exist_ok=True)
    # ~/.face has no suffix; hyprlock picks the decoder by extension or content.
    picture = avatar()
    if not picture.suffix:
        picture = link(directory, 'avatar', picture)
    lines = [f'$HYPR_LOCK_AVATAR = {picture}']
    for monitor, image in wallpapers().items():
        shown = link(directory, f'wallpaper-{monitor}', image)
        lines += ['background {', f'    monitor = {monitor}', f'    path = {shown}',
                  '    zindex = -3', '}']
    include = directory / 'lock.conf'
    temporary = directory / f'.lock.conf.{os.getpid()}'
    temporary.write_text('\n'.join(lines) + '\n')
    temporary.replace(include)
    (runtime_flag()).unlink(missing_ok=True)
    return include


def runtime_flag() -> Path:
    return Path(os.environ.get('XDG_RUNTIME_DIR', state_dir())) / 'hypr-lock-poweroff'


def armed() -> bool:
    try:
        return time.time() - runtime_flag().stat().st_mtime < CONFIRM_SECONDS
    except OSError:
        return False


def power() -> None:
    """The first click only arms the button; a second one shortly after powers off."""
    if armed():
        runtime_flag().unlink(missing_ok=True)
        subprocess.run(['systemctl', 'poweroff'])
    else:
        runtime_flag().touch()


def power_hint() -> str:
    if not armed():
        return ''
    sys.path.insert(0, str(HERE.parent / 'language'))
    from ui_strings import selected_code, text
    return text('lock.power_confirm', selected_code())


def main(argv: list[str]) -> None:
    if argv == ['power']:
        power()
    elif argv == ['power-hint']:
        print(power_hint())
    else:
        try:
            prepare()
        except Exception as error:  # noqa: BLE001 - the session must still lock
            print(f'lock screen decoration skipped: {error}', file=sys.stderr)
        os.execvp('hyprlock', ['hyprlock', *argv])


if __name__ == '__main__':
    main(sys.argv[1:])
