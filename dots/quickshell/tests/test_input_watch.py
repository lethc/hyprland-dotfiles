"""What a screen recording shows of the keyboard and the mouse: the names, the taps of the touchpad and the passwords left out."""
import ctypes.util
import importlib.util
import os
from pathlib import Path
import pty
import subprocess
import tempfile
import termios
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
spec = importlib.util.spec_from_file_location('input_watch', ROOT / 'scripts/input-watch.py')
watch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(watch)

CTRL, SHIFT, ALT, ALTGR, SUPER, C, H, TAB, ENTER, ACUTE, A, TWO, R = 29, 42, 56, 100, 125, 46, 35, 15, 28, 40, 30, 3, 19


class Asked:
    now = False

    def typing(self):
        return self.now


@unittest.skipUnless(ctypes.util.find_library('xkbcommon'), 'libxkbcommon unavailable')
class KeysTests(unittest.TestCase):
    def setUp(self):
        self.told, self.secrets = [], Asked()
        with mock.patch.dict(os.environ, {'LC_ALL': 'es_ES.UTF-8'}):
            self.watcher = watch.Watcher(watch.Keymap('es', ''), self.secrets, lambda: (7, 8), self.told.append)

    def tap(self, *codes):
        for code in codes:
            self.watcher.key(code, 1)
        for code in reversed(codes):
            self.watcher.key(code, 0)

    def test_text_is_what_it_writes(self):
        for keys in ((H,), (SHIFT, H), (39,), (ACUTE,), (A,), (ALTGR, TWO), (57,)):
            self.tap(*keys)
        self.assertEqual(self.told, [{'text': text} for text in 'hHñá@ '])

    def test_shortcuts_and_other_keys(self):
        for keys in ((CTRL, C), (SUPER, SHIFT, R), (SHIFT, TAB), (ENTER,)):
            self.tap(*keys)
        self.assertEqual(self.told, [{'key': 'c', 'mods': ['ctrl']}, {'key': 'r', 'mods': ['super', 'shift']},
                                     {'key': 'Tab', 'mods': ['shift']}, {'key': 'Return', 'mods': []}])

    def test_a_modifier_by_itself_only_if_nothing_else_was_used(self):
        self.tap(SUPER)
        self.tap(SHIFT)
        self.tap(ALTGR)
        self.watcher.key(CTRL, 1)
        self.watcher.click('left')
        self.watcher.key(CTRL, 0)
        self.assertEqual(self.told, [{'key': '', 'mods': ['super']}, {'click': 'left', 'x': 7, 'y': 8, 'mods': ['ctrl']}])

    def test_a_password_is_never_told(self):
        self.tap(H)
        self.secrets.now = True
        self.tap(H)
        self.tap(SUPER)
        self.tap(CTRL, C)
        self.watcher.click('right')
        self.assertEqual(self.told, [{'text': 'h'}, {'hide': True}, {'click': 'right', 'x': 7, 'y': 8, 'mods': []}])
        self.secrets.now = False
        self.tap(C)
        self.assertEqual(self.told[-1], {'text': 'c'})

    def test_only_what_was_asked_for(self):
        self.watcher.keys = self.watcher.clicks = False
        self.tap(H)
        self.tap(SUPER)
        self.watcher.click('left')
        self.assertEqual(self.told, [])


class SecretsTests(unittest.TestCase):
    def asked(self, window='foot', locked=False, terminal=False):
        compositor = mock.Mock()
        compositor.read = lambda what: {'activewindow': {'class': window}, 'locked': {} if locked is None else {'locked': locked}}[what]
        with mock.patch.object(watch, 'terminal_asks', lambda: terminal):
            return watch.Secrets(compositor).typing()

    def test_where_a_password_is_typed(self):
        self.assertFalse(self.asked())
        self.assertTrue(self.asked(locked=True))
        self.assertTrue(self.asked(locked=None))
        self.assertTrue(self.asked(terminal=True))
        for window in ('org.kde.polkit-kde-authentication-agent-1', 'org.keepassxc.KeePassXC', 'Proton Pass', 'pinentry-qt'):
            self.assertTrue(self.asked(window), window)

    def test_a_terminal_that_hides_what_it_reads(self):
        master, slave = pty.openpty()
        self.addCleanup(os.close, master)
        self.addCleanup(os.close, slave)

        def flags(line, echo):
            modes = termios.tcgetattr(slave)
            modes[3] = modes[3] & ~(termios.ICANON | termios.ECHO) | (termios.ICANON if line else 0) | (termios.ECHO if echo else 0)
            termios.tcsetattr(slave, termios.TCSANOW, modes)
            with mock.patch.object(watch.glob, 'glob', lambda _: [os.ttyname(slave)]):
                return watch.terminal_asks()
        self.assertFalse(flags(True, True))     # cat
        self.assertFalse(flags(False, False))   # a shell or an editor
        self.assertTrue(flags(True, False))     # sudo


class TouchpadTests(unittest.TestCase):
    def pad(self, **more):
        return watch.Touchpad(1000, 600, 10, True, **more)

    def touch(self, pad, seconds=.1, fingers=325, move=0):
        found = [pad.feed(1, fingers, 1, 0), pad.feed(1, watch.TOUCH, 1, 0)]
        for x in (500, 500 + move):
            found += [pad.feed(3, 0, x, 0), pad.feed(3, 1, 300, 0)]
        found += [pad.feed(1, watch.TOUCH, 0, seconds), pad.feed(1, fingers, 0, seconds)]
        return [button for button in found if button]

    def test_taps(self):
        pad = self.pad()
        self.assertEqual(self.touch(pad), ['left'])
        self.assertEqual(self.touch(pad, fingers=333), ['right'])
        self.assertEqual(self.touch(pad, fingers=334), ['middle'])
        self.assertEqual(self.touch(pad), ['left'])

    def test_moving_or_resting_is_no_tap(self):
        self.assertEqual(self.touch(self.pad(), move=80), [])
        self.assertEqual(self.touch(self.pad(), seconds=.5), [])

    def test_the_button_under_it(self):
        def press(pad, x, y):
            for event in ((1, 325, 1), (1, watch.TOUCH, 1), (3, 0, x), (3, 1, y)):
                pad.feed(*event, 0)
            return pad.feed(1, watch.LEFT, 1, .05), pad.feed(1, watch.TOUCH, 0, .1)
        self.assertEqual(press(self.pad(), 900, 580), ('right', None))
        self.assertEqual(press(self.pad(), 100, 580), ('left', None))
        self.assertEqual(press(self.pad(), 900, 100), ('left', None))
        self.assertEqual(press(self.pad(by_fingers=True), 900, 580), ('left', None))


STATE = '''import QtQuick
import QtTest
import "core"
import "services"
TestCase {
 id: test; name: "InputShow"; when: windowShown; visible: true
 QtObject { id: recorder; property string phase: "idle"; property var state: ({keys: false, clicks: false, output: "eDP-1", region: ""}) }
 TextInput { id: password }
 InputShowState { id: input; recorder: recorder }
 SignalSpy { id: clicks; target: input; signalName: "clicked" }
 readonly property var reader: input.children.find(child => child.starts !== undefined)
 function begin(keys, mouse) { recorder.state = {keys: keys, clicks: mouse, output: "eDP-1", region: ""}; recorder.phase = "recording" }
 function init() { recorder.phase = "idle"; reader.starts = []; password.focus = false; clicks.clear() }
 function test_the_reader_starts_once_with_everything_it_has_to_tell() {
  begin(true, true); compare(reader.starts, ["/scripts/input-watch.py --keys --clicks"]);
  recorder.state = Object.assign({}, recorder.state); compare(reader.starts.length, 1);
  recorder.phase = "paused"; verify(!reader.running); recorder.phase = "recording"; compare(reader.starts.length, 2);
  recorder.phase = "saving"; verify(!reader.running);
 }
 function test_nothing_is_read_if_it_was_not_asked_for() { begin(false, false); compare(reader.starts, []); verify(!reader.running) }
 function test_what_it_tells_shows_and_goes_away() {
  begin(true, true); input.receive('{"text":"a"}'); input.receive("rubbish"); input.receive('{"click":"right","x":3,"y":4,"mods":[]}');
  compare(input.pills.length, 2); verify(input.shown); compare(clicks.count, 1); compare(clicks.signalArguments[0][0], "right");
  tryCompare(input, "shown", false, 2500); compare(input.pills.length, 2); input.receive('{"text":"b"}'); compare(input.pills.map(p => p.text), ["b"]);
  recorder.phase = "paused"; verify(!input.shown);
 }
 function test_the_passwords_of_the_shell_are_left_out() {
  begin(true, true); input.receive('{"text":"a"}'); password.forceActiveFocus(); SecretInput.field = password; input.receive('{"text":"b"}'); verify(!input.shown);
  input.receive('{"click":"left","x":1,"y":1,"mods":[]}'); verify(input.shown); compare(input.pills.map(p => p.click), ["left"]);
  password.focus = false; input.receive('{"text":"c"}'); compare(input.pills[1].text, "c");
 }
}
'''


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
class StateTests(unittest.TestCase):
    def test_state(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'services'):
                (root / folder).mkdir()
            (root / 'core/SecretInput.qml').write_text((ROOT / 'core/SecretInput.qml').read_text())
            (root / 'core/Paths.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { function script(name) { return "/scripts/" + name } }\n')
            (root / 'core/qmldir').write_text('singleton SecretInput 1.0 SecretInput.qml\nsingleton Paths 1.0 Paths.qml\n')
            (root / 'services/InputShowLogic.js').write_text((ROOT / 'services/InputShowLogic.js').read_text())
            (root / 'services/Scope.qml').write_text('import QtQuick\nItem { }\n')
            (root / 'services/SplitParser.qml').write_text('import QtQuick\nQtObject { signal read(string line) }\n')
            (root / 'services/Process.qml').write_text('import QtQuick\nItem { property var command; property bool running: false; property SplitParser stdout; property var starts: []\n'
                                                       ' onRunningChanged: if (running) starts = starts.concat([command.slice(1).join(" ")]) }\n')
            source = (ROOT / 'services/InputShowState.qml').read_text().replace('import Quickshell\n', '').replace('import Quickshell.Io\n', '')
            (root / 'services/InputShowState.qml').write_text(source)
            (root / 'tst_state.qml').write_text(STATE)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_state.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
