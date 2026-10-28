#!/usr/bin/env python3
"""Synchronous selection/text prompts rendered by the running Quickshell instance."""
import argparse
import json
import os
from pathlib import Path
import stat
import shutil
import signal
import subprocess
import sys
import time
import uuid


def runtime_directory():
    runtime = os.environ.get('XDG_RUNTIME_DIR')
    if not runtime:
        raise RuntimeError('XDG_RUNTIME_DIR is not set')
    parent = Path(runtime)
    if parent.stat().st_uid != os.getuid():
        raise RuntimeError('The runtime directory belongs to another user')
    directory = parent / 'quickshell-menus'
    directory.mkdir(mode=0o700, exist_ok=True)
    info = directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid():
        raise RuntimeError('Invalid menu runtime directory')
    directory.chmod(0o700)
    return directory


def ipc(*args):
    config = Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home() / '.config'))) / 'quickshell'
    command = ['quickshell', 'ipc', '-p', str(config), 'call', 'menus', *args]
    for attempt in range(20):
        result = subprocess.run(command, capture_output=True, text=True, timeout=5)
        message = result.stderr.strip() or result.stdout.strip()
        if 'Not ready to accept queries yet' in message and attempt < 19:
            time.sleep(0.1)
            continue
        if result.returncode:
            raise RuntimeError(message or 'Quickshell is not running')
        return result.stdout.strip()



def focused_monitor():
    result = subprocess.run(['hyprctl', '-j', 'monitors'], capture_output=True, text=True, timeout=2, check=True)
    monitors = json.loads(result.stdout)
    return next(m['name'] for m in monitors if m.get('focused') and not m.get('disabled'))


def make_items(lines, relative_to=None, images=False, indices=False):
    base = Path(relative_to).expanduser() if relative_to else None
    items = []
    for index, line in enumerate(lines):
        value = line.rstrip('\n')
        if not value:
            continue
        label = value
        if base:
            try:
                label = str(Path(value).relative_to(base))
            except ValueError:
                pass
        items.append(dict(label=label, value=str(index) if indices else value, icon=Path(value).as_uri() if images and Path(value).is_absolute() else ''))
    return items


def choose(items=None, prompt='', input_mode=False, initial='', timeout=600, relative_to=None, images=False, indices=False, web_mode=False, engine=""):
    directory = runtime_directory()
    token = uuid.uuid4().hex
    request = directory / (token + '.request.json')
    response = directory / (token + '.result.json')
    payload = dict(id=token, prompt=prompt, mode='web' if web_mode else 'input' if input_mode else 'select',
                   initial=initial, monitor=focused_monitor(),
                   items=list(items or []) if web_mode else make_items(items or [], relative_to, images, indices), engine=engine)
    accepted = False
    try:
        # O_EXCL and 0600: paths/queries never enter the repo or a shared /tmp file.
        fd = os.open(request, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, 'w') as stream:
            json.dump(payload, stream)
        reply = ipc('open', token)
        if reply != 'ok':
            raise RuntimeError(reply or 'Quickshell did not accept the menu')
        accepted = True
        deadline = time.monotonic() + timeout
        next_check = time.monotonic() + 2
        while time.monotonic() < deadline:
            try:
                result = json.loads(response.read_text())
                if result.get('id') != token:
                    raise RuntimeError('Invalid menu response')
                return result.get('value') if result.get('accepted') else None
            except (FileNotFoundError, json.JSONDecodeError):
                if time.monotonic() >= next_check:
                    next_check = time.monotonic() + 2
                    try:
                        active = ipc('status', token) == 'active'
                    except (RuntimeError, OSError, subprocess.SubprocessError):
                        active = False
                    if not active:
                        # Give a pending response write time to finish. A shell
                        # reload or a replaced menu cancels the old client too.
                        time.sleep(0.1)
                        if not response.exists():
                            return None
                time.sleep(0.025)
        raise RuntimeError('Menu timed out')
    finally:
        if accepted and not response.exists():
            try:
                ipc('cancel', token)
                for _ in range(20):
                    if response.exists():
                        break
                    time.sleep(0.025)
            except (RuntimeError, OSError, subprocess.SubprocessError):
                pass
        request.unlink(missing_ok=True)
        response.unlink(missing_ok=True)


def main():
    def interrupted(signum, frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, interrupted)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('-p', '--prompt', default='')
    parser.add_argument('--web', action='store_true', help='Web search with a default engine and explicit engine selection')
    parser.add_argument('--engine', default='')
    parser.add_argument('--input', action='store_true', help='Return typed text instead of a list selection')
    parser.add_argument('--initial', default='')
    parser.add_argument('--relative-to')
    parser.add_argument('--images', action='store_true')
    parser.add_argument('--index', action='store_true', help='Return original zero-based line index')
    args = parser.parse_args()
    try:
        value = choose(json.load(sys.stdin) if args.web else [] if args.input else sys.stdin, args.prompt, args.input, args.initial,
                       relative_to=args.relative_to, images=args.images, indices=args.index, web_mode=args.web, engine=args.engine)
        if value is None:
            return 1
        print(value)
        return 0
    except (RuntimeError, OSError, ValueError, StopIteration, subprocess.SubprocessError) as error:
        print(f'quickshell-menu: {error}', file=sys.stderr)
        if shutil.which('notify-send'):
            subprocess.run(['notify-send', 'Quickshell', str(error)], check=False)
        return 2
    except KeyboardInterrupt:
        return 1


if __name__ == '__main__':
    sys.exit(main())
