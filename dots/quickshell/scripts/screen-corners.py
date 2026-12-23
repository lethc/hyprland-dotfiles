#!/usr/bin/env python3
"""Which corners at the foot of each monitor have the rounded corner of a window in them?

Prints one JSON line, {"HDMI-A-1": {"left": true, "right": false}}, whenever the answer changes.
Such a window leaves a small gap of wallpaper outside its rounded corner, which the Skyline bar's
fade fills (modules/bar/BarFade.qml). The window is one that config/window_geometry.lua tags as a
Snap cell (maximised or any zone) that reaches that corner, edge to edge (geometry-snap-flush) and
not square (no geometry-snap-square).

Hyprland's event socket says when to look again; a slow poll catches what sends no event, such
as a tag changing after the window was already placed.
"""
import json
import os
import select
import socket
import subprocess
import sys
import time

CELL = 'geometry-snap-cell-'
FLUSH = 'geometry-snap-flush'
SQUARE = 'geometry-snap-square'
SETTLE = (0.12, 0.6)   # seconds after an event at which to look again
POLL = 2.0             # seconds between looks when nothing happens
# Events that can change what is on screen; the rest (title changes, mouse, screencast...) are noise.
EVENTS = {'openwindow', 'closewindow', 'movewindow', 'movewindowv2', 'workspace', 'workspacev2',
          'focusedmon', 'focusedmonv2', 'activespecial', 'activespecialv2', 'changefloatingmode',
          'fullscreen', 'configreloaded', 'monitoradded', 'monitorremoved', 'monitoraddedv2',
          'monitorremovedv2', 'moveworkspace', 'moveworkspacev2', 'minimized', 'urgent'}


def tag_zone(tag):
    """The zone {x, y, width, height} a Snap cell tag names, or None for any other tag."""
    if not tag.startswith(CELL):
        return None
    try:
        values = [float(part) for part in tag[len(CELL):].rstrip('*').split('_')]
    except ValueError:
        return None
    return values if len(values) == 4 else None


def foot_corners(zone):
    """The corners at the foot of the screen that a zone reaches: some of 'left' and 'right'."""
    if zone is None or zone[1] + zone[3] < 0.999:
        return set()
    return {side for side, reached in (('left', zone[0] <= 0.001), ('right', zone[0] + zone[2] >= 0.999)) if reached}


def rounded_corners(client):
    """The corners of the screen where an edge-to-edge window has a rounded corner of its own."""
    tags = [tag.rstrip('*') for tag in client.get('tags') or []]
    if not (client.get('mapped') and not client.get('hidden') and client.get('floating')
            and (client.get('fullscreen') or 0) < 2   # real fullscreen has no corners at all
            and FLUSH in tags and SQUARE not in tags):
        return set()
    return set().union(*(foot_corners(tag_zone(tag)) for tag in tags))


def covered(clients, monitors):
    """{monitor name: {left, right: whether a visible window has a rounded corner there}}."""
    result = {}
    for monitor in monitors:
        visible = {(monitor.get('activeWorkspace') or {}).get('name'), (monitor.get('specialWorkspace') or {}).get('name')}
        visible.discard(None)
        visible.discard('')
        found = set().union(*(
            rounded_corners(client) for client in clients
            if client.get('monitor') == monitor.get('id') and (client.get('workspace') or {}).get('name') in visible))
        result[monitor['name']] = {side: side in found for side in ('left', 'right')}
    return result


def hyprctl(what):
    return json.loads(subprocess.run(['hyprctl', '-j', what], capture_output=True, text=True, timeout=3).stdout)


def look():
    try:
        return covered(hyprctl('clients'), hyprctl('monitors'))
    except (OSError, ValueError, subprocess.SubprocessError, KeyError):
        return None  # Hyprland is busy or restarting; keep the last answer


def event_socket():
    path = os.path.join(os.environ.get('XDG_RUNTIME_DIR', f'/run/user/{os.getuid()}'), 'hypr',
                        os.environ.get('HYPRLAND_INSTANCE_SIGNATURE', ''), '.socket2.sock')
    connection = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    connection.connect(path)
    return connection


def main():
    last = None
    try:
        events = event_socket()
    except OSError:
        events = None  # no event socket: the poll alone keeps it right, a little later
    buffer = b''
    due = [0.0]   # the first look happens at once
    parent = os.getppid()
    # Quickshell closes our pipe on a reload or restart, but we only write when the answer
    # changes: without this check we would idle on, forever, as an orphan.
    while os.getppid() == parent:
        now = time.monotonic()
        while due and due[0] <= now:
            due.pop(0)
            current = look()
            if current is not None and current != last:
                print(json.dumps(current), flush=True)
                last = current
        wait = (due[0] - now) if due else POLL
        if events is None:
            time.sleep(max(0.05, wait))
            if not due:
                due.append(time.monotonic())
            continue
        ready, _, _ = select.select([events], [], [], max(0.0, wait))
        if not ready:
            if not due:
                due.append(time.monotonic())
            continue
        data = events.recv(65536)
        if not data:
            return
        buffer += data
        *lines, buffer = buffer.split(b'\n')
        if any(line.split(b'>>', 1)[0].decode(errors='replace') in EVENTS for line in lines):
            moment = time.monotonic()
            due[:] = sorted(set(due + [moment + delay for delay in SETTLE]))


if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
