"""Push the generated palette into Foot windows that are already open.

Foot reads its colours when a window starts and its SIGUSR1/SIGUSR2 only switch between the two
cached slots, so a palette change used to reach only the programs that redraw themselves (herdr,
tmux...) and left the terminal's own background, foreground and ANSI colours as they were.
Foot does accept the standard xterm colour sequences, so the new colours are written to the
terminal of each Foot window: the same technique `pywal` uses.
"""
import os
from pathlib import Path

TERMINALS = ('foot', 'footclient')
SLOTS = ('foreground', 'background', 'selection-foreground', 'selection-background')
OSC = {'foreground': 10, 'background': 11, 'selection-background': 17, 'selection-foreground': 19}
PALETTE_KEYS = [f'regular{i}' for i in range(8)] + [f'bright{i}' for i in range(8)]


def read_colours(text, mode):
    """The `[colors-<mode>]` section of a generated foot.ini as {key: rrggbb}."""
    colours, inside = {}, False
    for line in text.splitlines():
        line = line.strip()
        if line.startswith('['):
            inside = line == f'[colors-{mode}]'
        elif inside and '=' in line:
            key, value = (part.strip() for part in line.split('=', 1))
            if len(value) == 6 and all(c in '0123456789abcdefABCDEF' for c in value):
                colours[key] = value.lower()
    return colours


def spec(value):
    return f'rgb:{value[0:2]}/{value[2:4]}/{value[4:6]}'


def sequence(colours):
    """OSC 10/11/17/19 for the default colours and one OSC 4 for the 16 ANSI colours."""
    out = ''
    for key in SLOTS:
        if key in colours:
            out += f'\033]{OSC[key]};{spec(colours[key])}\033\\'
    palette = ';'.join(f'{index};{spec(colours[key])}' for index, key in enumerate(PALETTE_KEYS) if key in colours)
    if palette:
        out += f'\033]4;{palette}\033\\'
    return out


def _stat(proc, pid):
    """(command, parent pid) from /proc/<pid>/stat, whose command may contain spaces."""
    try:
        text = (Path(proc) / str(pid) / 'stat').read_text()
    except OSError:
        return None
    start, end = text.find('('), text.rfind(')')
    fields = text[end + 2:].split()
    return text[start + 1:end], int(fields[1])


def terminal_ttys(proc='/proc', uid=None):
    """The pseudo-terminals of the programs running inside a Foot window of this user."""
    uid = os.getuid() if uid is None else uid
    parents, ttys = {}, {}
    for entry in Path(proc).iterdir():
        if not entry.name.isdigit():
            continue
        try:
            if entry.stat().st_uid != uid:
                continue
        except OSError:
            continue
        info = _stat(proc, entry.name)
        if info is None:
            continue
        parents[int(entry.name)] = info
        try:
            tty = os.readlink(entry / 'fd/0')
        except OSError:
            continue
        if tty.startswith('/dev/pts/'):
            ttys[int(entry.name)] = tty

    def inside_terminal(pid):
        for _ in range(64):
            info = parents.get(pid)
            if info is None:
                return False
            if info[0] in TERMINALS:
                return True
            pid = info[1]
        return False

    return sorted({tty for pid, tty in ttys.items() if inside_terminal(pid) and parents[pid][0] not in TERMINALS})


def push(foot_ini, mode, proc='/proc'):
    """Write the palette to every Foot terminal; returns how many were reached."""
    data = sequence(read_colours(foot_ini, mode)).encode()
    if not data:
        return 0
    reached = 0
    for tty in terminal_ttys(proc):
        try:
            descriptor = os.open(tty, os.O_WRONLY | os.O_NOCTTY | os.O_NONBLOCK)
        except OSError:
            continue
        try:
            os.write(descriptor, data)
            reached += 1
        except OSError:
            pass
        finally:
            os.close(descriptor)
    return reached
