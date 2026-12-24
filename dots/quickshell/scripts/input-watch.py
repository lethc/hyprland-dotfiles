#!/usr/bin/env python3
"""Tells the keys and the clicks as they happen, for a screen recording that shows them.

It only reads /dev/input (the user is in the `input` group), and nothing leaves its standard
output, one JSON object per line: {"text": "ñ"}, {"key": "Tab", "mods": ["alt"]} or
{"click": "right", "x": 10, "y": 20, "mods": []}. Keys typed where a password is being asked
for are not told; {"hide": true} takes back what was just told.
"""
import argparse
import ctypes
import ctypes.util
import glob
import json
import os
from pathlib import Path
import re
import select
import socket
import struct
import sys
import termios
import time

EVENT = struct.Struct('llHHi')
EV_KEY, EV_ABS = 1, 3
LEFT, RIGHT, MIDDLE = 272, 273, 274
BUTTONS = {LEFT: 'left', RIGHT: 'right', MIDDLE: 'middle'}
TOUCH, FINGERS = 330, {325: 1, 333: 2, 334: 3}  # BTN_TOUCH and BTN_TOOL_FINGER, DOUBLETAP, TRIPLETAP
TAPS = {1: 'left', 2: 'right', 3: 'middle'}
TAP_SECONDS, TAP_MILLIMETRES = .18, 1.6
MODIFIERS = {29: 'ctrl', 97: 'ctrl', 56: 'alt', 125: 'super', 126: 'super', 42: 'shift', 54: 'shift', 100: ''}  # AltGr only writes.
ORDER = ('super', 'ctrl', 'alt', 'shift')
SECRET_WINDOWS = re.compile(r'polkit|pinentry|gcr-prompter|askpass|kwallet|seahorse|keepass|bitwarden|1password|proton.?pass|enpass', re.I)
CHECK_SECONDS = .1


class Compositor:
    def __init__(self):
        self.path = f"{os.environ.get('XDG_RUNTIME_DIR', '')}/hypr/{os.environ.get('HYPRLAND_INSTANCE_SIGNATURE', '')}/.socket.sock"

    def ask(self, request):
        try:
            with socket.socket(socket.AF_UNIX) as link:
                link.settimeout(.3)
                link.connect(self.path)
                link.sendall(request.encode())
                answer = b''
                while part := link.recv(8192):
                    answer += part
            return answer.decode(errors='replace')
        except OSError:
            return ''

    def read(self, request):
        try:
            value = json.loads(self.ask('j/' + request))
            return value if isinstance(value, dict) else {}
        except ValueError:
            return {}


def terminal_asks():
    """A terminal of the user reads a line without showing it, which is how sudo, ssh or read -s ask for a secret.
    A shell or an editor draws what is typed itself, reading key by key (ICANON off)."""
    for path in glob.glob('/dev/pts/[0-9]*'):
        try:
            if os.stat(path).st_uid != os.getuid():
                continue
            terminal = os.open(path, os.O_RDONLY | os.O_NOCTTY | os.O_NONBLOCK)
            try:
                flags = termios.tcgetattr(terminal)[3]
            finally:
                os.close(terminal)
        except (OSError, termios.error):
            continue
        if flags & termios.ICANON and not flags & termios.ECHO:
            return True
    return False


class Secrets:
    """Whether what is typed now is a password, as far as it can be known from outside."""
    def __init__(self, compositor):
        self.compositor, self.checked, self.asked = compositor, 0, False

    def typing(self):
        now = time.monotonic()
        if now - self.checked > CHECK_SECONDS:
            window = self.compositor.read('activewindow')
            locked = self.compositor.read('locked').get('locked')
            # Without an answer about the lock it could be a password: not told.
            self.asked = locked is not False or bool(SECRET_WINDOWS.search(f"{window.get('class', '')} {window.get('initialClass', '')}")) or terminal_asks()
            self.checked = now
        return self.asked


class Keymap:
    """The user's layout, with its dead keys, from libxkbcommon."""
    def __init__(self, layout, variant, options=''):
        self.lib = lib = ctypes.CDLL(ctypes.util.find_library('xkbcommon') or 'libxkbcommon.so.0')
        for name in ('xkb_context_new', 'xkb_keymap_new_from_names', 'xkb_state_new', 'xkb_compose_table_new_from_locale', 'xkb_compose_state_new'):
            getattr(lib, name).restype = ctypes.c_void_p
        lib.xkb_state_key_get_one_sym.restype = ctypes.c_uint32

        class Names(ctypes.Structure):
            _fields_ = [(name, ctypes.c_char_p) for name in ('rules', 'model', 'layout', 'variant', 'options')]
        self.p = ctypes.c_void_p
        context = self.p(lib.xkb_context_new(0))
        keymap = None
        for names in (Names(b'evdev', b'pc105', layout.encode(), variant.encode(), options.encode()), Names(b'evdev', b'pc105', b'us', b'', b'')):
            keymap = lib.xkb_keymap_new_from_names(context, ctypes.byref(names), 0)
            if keymap:
                break
        if not keymap:
            raise RuntimeError('no keymap')
        self.keymap, self.state = self.p(keymap), self.p(lib.xkb_state_new(self.p(keymap)))
        table = lib.xkb_compose_table_new_from_locale(context, (os.environ.get('LC_ALL') or os.environ.get('LC_CTYPE') or os.environ.get('LANG') or 'C.UTF-8').encode(), 0)
        self.compose = self.p(lib.xkb_compose_state_new(self.p(table), 0)) if table else None

    def update(self, code, down):
        self.lib.xkb_state_update_key(self.state, code + 8, int(down))

    def plain(self, code):
        """The name of the key by itself, whatever modifiers are held: "c", "Return"."""
        symbols = ctypes.POINTER(ctypes.c_uint32)()
        count = self.lib.xkb_keymap_key_get_syms_by_level(self.keymap, code + 8, 0, 0, ctypes.byref(symbols))
        if count < 1:
            return ''
        text, name = ctypes.create_string_buffer(64), ctypes.create_string_buffer(64)
        self.lib.xkb_keysym_to_utf8(symbols[0], text, 64)
        self.lib.xkb_keysym_get_name(symbols[0], name, 64)
        written = text.value.decode(errors='replace')
        return written if written.isprintable() and written.strip() else name.value.decode()

    def written(self, code):
        """What the key writes now; None while a dead key waits for its letter."""
        text = ctypes.create_string_buffer(64)
        if self.compose:
            self.lib.xkb_compose_state_feed(self.compose, self.lib.xkb_state_key_get_one_sym(self.state, code + 8))
            status = self.lib.xkb_compose_state_get_status(self.compose)
            if status == 1:
                return None
            if status == 2:
                self.lib.xkb_compose_state_get_utf8(self.compose, text, 64)
                return text.value.decode(errors='replace')
            if status == 3:
                return None
        self.lib.xkb_state_key_get_utf8(self.state, code + 8, text, 64)
        return text.value.decode(errors='replace')


class Watcher:
    def __init__(self, keymap, secrets, pointer, tell, keys=True, clicks=True):
        self.keymap, self.secrets, self.pointer, self.tell = keymap, secrets, pointer, tell
        self.keys, self.clicks = keys, clicks
        self.held, self.alone, self.hidden = {}, None, False

    def mods(self, *kinds):
        now = set(self.held.values())
        return [name for name in ORDER if name in now and name in kinds]

    def secret(self):
        if self.secrets.typing():
            if not self.hidden:
                self.tell({'hide': True})
            self.hidden = True
        else:
            self.hidden = False
        return self.hidden

    def key(self, code, value):
        if value != 2:
            self.keymap.update(code, value)
        if code in MODIFIERS:
            if value == 1:
                self.held[code] = MODIFIERS[code]
                self.alone = code
            elif value == 0:
                name = self.held.pop(code, '')
                if self.alone == code and name in ('super', 'ctrl', 'alt') and self.keys and not self.secret():
                    self.tell({'key': '', 'mods': [name]})
                self.alone = None
            return
        self.alone = None
        if value == 0 or not self.keys or self.secret():
            return
        mods = self.mods('super', 'ctrl', 'alt')
        if not mods:
            text = self.keymap.written(code)
            if text is None:
                return
            if text and text.isprintable():
                self.tell({'text': text})
                return
        name = self.keymap.plain(code)
        if name and name != 'NoSymbol':
            self.tell({'key': name, 'mods': self.mods(*ORDER)})

    def click(self, button):
        self.alone = None
        if self.clicks:
            x, y = self.pointer()
            self.tell({'click': button, 'x': x, 'y': y, 'mods': self.mods(*ORDER)})


class Touchpad:
    """Its clicks, as libinput makes them: taps with one, two or three fingers, and the button's right corner."""
    def __init__(self, width, height, resolution, corners, by_fingers=False):
        self.size, self.resolution = (width, height), max(1, resolution)
        self.corners, self.by_fingers = corners, by_fingers
        self.at, self.start = [0, 0], None
        self.began = self.fingers = 0
        self.moved = self.pressed = False

    def feed(self, kind, code, value, now):
        """The button clicked by this event, or None."""
        if kind == EV_ABS and code in (0, 1):
            self.at[code] = value
            if self.start is None:
                self.start = [None, None]
            if self.start[code] is None:
                self.start[code] = value
            elif abs(value - self.start[code]) > TAP_MILLIMETRES * self.resolution:
                self.moved = True
        elif kind == EV_KEY and code == TOUCH:
            if value:
                self.began, self.start, self.moved, self.pressed, self.fingers = now, [None, None], False, False, max(1, self.fingers)
            else:
                tapped = not self.moved and not self.pressed and now - self.began <= TAP_SECONDS
                button = TAPS.get(self.fingers) if tapped else None
                self.fingers = 0
                return button
        elif kind == EV_KEY and code in FINGERS:
            if value:
                # A finger that lands moves the average position: only the travel after it counts.
                self.fingers, self.start = max(self.fingers, FINGERS[code]), [None, None]
        elif kind == EV_KEY and code in BUTTONS and value == 1:
            self.pressed = True
            if code == LEFT and self.by_fingers:
                return TAPS.get(self.fingers, 'left')
            if code == LEFT and self.corners and self.at[1] > self.size[1] * .84 and self.at[0] > self.size[0] * .5:
                return 'right'
            return BUTTONS[code]
        return None


class Device:
    def __init__(self, path, compositor):
        information = Path('/sys/class/input') / Path(path).name / 'device'
        bits = [int(word, 16) for word in (information / 'capabilities/key').read_text().split()][::-1]
        has = lambda code: code // 64 < len(bits) and bool(bits[code // 64] >> code % 64 & 1)
        self.useful = has(LEFT) or has(28) or any(has(code) for code in MODIFIERS)
        self.touchpad = None
        if not self.useful:
            return
        self.file = os.open(path, os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
        if has(TOUCH) and has(325):
            import fcntl
            axis = lambda code: struct.unpack('6i', fcntl.ioctl(self.file, 0x80184540 + code, bytes(24)))
            properties = int((information / 'properties').read_text().split()[-1], 16)
            fingers = compositor.read('getoption input:touchpad:clickfinger_behavior').get('bool') is True
            taps = compositor.read('getoption input:touchpad:tap-to-click').get('bool') is not False
            horizontal, vertical = axis(0), axis(1)
            self.touchpad = Touchpad(horizontal[2], vertical[2], horizontal[5], bool(properties & 4), fingers)
            self.taps = taps

    def read(self, watcher):
        data = os.read(self.file, EVENT.size * 64)
        for seconds, micros, kind, code, value in EVENT.iter_unpack(data[:len(data) // EVENT.size * EVENT.size]):
            if self.touchpad:
                button = self.touchpad.feed(kind, code, value, seconds + micros / 1e6)
                if button and (self.taps or code != TOUCH):
                    watcher.click(button)
            elif kind == EV_KEY and code in BUTTONS:
                if value == 1:
                    watcher.click(BUTTONS[code])
            elif kind == EV_KEY and code < 256:
                watcher.key(code, value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--keys', action='store_true')
    parser.add_argument('--clicks', action='store_true')
    options = parser.parse_args()
    ctypes.CDLL(None).prctl(1, 15)  # PR_SET_PDEATHSIG, SIGTERM: it never outlives the bar.
    if os.getppid() == 1:
        return 0
    compositor = Compositor()
    option = lambda name: str(compositor.read('getoption input:' + name).get('str') or '').replace('[[EMPTY]]', '')

    def pointer():
        place = compositor.read('cursorpos')
        return place.get('x', 0), place.get('y', 0)

    def tell(event):
        print(json.dumps(event, ensure_ascii=False), flush=True)

    watcher = Watcher(Keymap(option('kb_layout') or 'us', option('kb_variant'), option('kb_options')), Secrets(compositor), pointer, tell, options.keys, options.clicks)
    devices, seen = {}, set()
    poller = select.poll()
    while True:
        # A keyboard or a mouse may be connected meanwhile.
        found = set(glob.glob('/dev/input/event*'))
        for path in found - seen:
            try:
                device = Device(path, compositor)
                if device.useful:
                    devices[device.file] = device
                    poller.register(device.file, select.POLLIN)
            except OSError:
                continue
        seen = found
        limit = time.monotonic() + 2
        while (left := limit - time.monotonic()) > 0:
            for file, _ in poller.poll(left * 1000):
                try:
                    devices[file].read(watcher)
                except BlockingIOError:
                    continue
                except OSError:
                    poller.unregister(file)
                    os.close(file)
                    del devices[file]


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
