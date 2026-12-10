#!/usr/bin/env python3
"""Start hyprlock on the wallpaper shown now, and serve its power button.

Locking must never depend on the decoration: any failure while preparing it is
ignored and hyprlock starts anyway.
"""
import os
from pathlib import Path
import pwd
import re
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
CONFIRM_SECONDS = 4
ACCOUNT_ICONS = Path('/var/lib/AccountsService/icons')
SDDM_FACES = Path('/usr/share/sddm/faces')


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


def profile_pictures() -> list[Path]:
    """Where desktops and display managers keep the user's profile picture."""
    user = os.environ.get('USER') or pwd.getpwuid(os.getuid()).pw_name
    return [Path.home() / '.face', Path.home() / '.face.icon',
            ACCOUNT_ICONS / user, SDDM_FACES / f'{user}.face.icon']


def square(source: Path, directory: Path) -> Path:
    """A square PNG copy: the round frame would stretch a wide photo into a pill,
    and names such as ~/.face say nothing about the format."""
    from PIL import Image, ImageOps

    stamp = f'{source}\n{source.stat().st_mtime_ns}'
    copy, record = directory / 'avatar.png', directory / 'avatar.source'
    if copy.is_file() and record.is_file() and record.read_text() == stamp:
        return copy
    with Image.open(source) as image:
        fitted = ImageOps.fit(ImageOps.exif_transpose(image).convert('RGBA'), (256, 256))
    temporary = directory / f'.avatar.{os.getpid()}.png'
    fitted.save(temporary)
    temporary.replace(copy)
    record.write_text(stamp)
    return copy


def avatar(directory: Path) -> Path:
    """The first picture that can be read, or the bundled one."""
    for source in profile_pictures():
        try:
            if source.is_file():
                return square(source, directory)
        except Exception as error:  # noqa: BLE001 - try the next one
            print(f'profile picture {source} skipped: {error}', file=sys.stderr)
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
    lines = [f'$HYPR_LOCK_AVATAR = {avatar(directory)}']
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
