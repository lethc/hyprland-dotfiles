"""Copies an emoji and, when wtype is installed, types it into the focused window.

Run after the picker closed: the window that had focus before the launcher gets
it back within a few milliseconds, so typing waits briefly for that.
"""
import shutil
import subprocess
import sys
import time

FOCUS_DELAY = 0.15


def insert(emoji, which=shutil.which, run=subprocess.run, sleep=time.sleep):
    """Returns whether the emoji was typed; it is always copied first."""
    run(['wl-copy', '--', emoji], check=False)
    typer = which('wtype')
    if not typer:
        return False
    sleep(FOCUS_DELAY)
    return run([typer, '--', emoji], check=False).returncode == 0


if __name__ == '__main__':
    if len(sys.argv) != 2 or not sys.argv[1]:
        sys.exit(2)
    insert(sys.argv[1])
