"""The screen recorder: its process, with stand-ins for the programs it runs, its control in the bar and its panel."""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time
import unittest

from tests import test_recording_control as audio
from tests import test_tray_arrow as tray

ROOT, RUNNER = tray.ROOT, tray.RUNNER
SCRIPT = ROOT / 'scripts/screen-record.py'

FAKE = r'''#!/usr/bin/python3
import json, os, signal, sys, time
from pathlib import Path
name, args, root = Path(sys.argv[0]).name, sys.argv[1:], Path(os.environ['FAKE'])
def log(*what):
    with open(root / 'log', 'a') as out: out.write(json.dumps([name, *what]) + '\n')
log(*args)
if name == 'slurp':
    (root / 'boxes').write_text(sys.stdin.read())
    if (root / 'wait').exists(): time.sleep(20)
    if not (root / 'region').exists(): sys.exit(1)
    print((root / 'region').read_text())
elif name == 'hyprctl':
    window = lambda name, at: {'at': at, 'size': [100, 50], 'mapped': True, 'hidden': False, 'workspace': {'name': name}}
    print(json.dumps([{'x': 0, 'y': 0, 'width': 1920, 'height': 1080, 'scale': 1.5, 'activeWorkspace': {'name': '1'}, 'specialWorkspace': {'name': ''}}]
                     if args[0] == 'monitors' else [window('1', [10, 20]), window('2', [30, 40])]))
elif name == 'xdg-user-dir':
    print(os.environ['HOME'])
elif name == 'notify-send':
    if (root / 'wait').exists(): time.sleep(20)
    print((root / 'click').read_text() if (root / 'click').exists() else '')
elif name == 'systemd-inhibit':
    time.sleep(30)
elif name == 'gpu-screen-recorder':
    if (root / 'broken').exists():
        print('gsr info: hello\ngsr error: no such monitor', file=sys.stderr); sys.exit(51)
    def stop(*_):
        Path(args[args.index('-o') + 1]).write_text('video'); log('saved'); os._exit(0)
    signal.signal(signal.SIGINT, stop); signal.signal(signal.SIGUSR2, lambda *_: log('pause'))
    (root / 'ready').touch()
    while True: time.sleep(.05)
'''


class RecorderTests(unittest.TestCase):
    def setUp(self):
        # A stand-in may still be writing when its test ends.
        directory = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for name in ('slurp', 'hyprctl', 'xdg-user-dir', 'xdg-open', 'notify-send', 'systemd-inhibit', 'gpu-screen-recorder', 'gdbus'):
            (self.root / 'bin').mkdir(exist_ok=True)
            (self.root / 'bin' / name).write_text(FAKE)
            (self.root / 'bin' / name).chmod(0o755)
        self.env = {**os.environ, 'HOME': str(self.root), 'XDG_RUNTIME_DIR': str(self.root), 'FAKE': str(self.root),
                    'PATH': f'{self.root}/bin:/usr/bin', 'SCREEN_RECORD_SETTLE': '0'}

    def start(self, *args):
        process = subprocess.Popen(['python3', str(SCRIPT), 'start', '--output', 'eDP-1', *args], env=self.env)
        self.addCleanup(process.wait)
        self.addCleanup(process.kill)
        return process

    def run_script(self, *args):
        return subprocess.run(['python3', str(SCRIPT), *args], env=self.env, timeout=10).returncode

    def state(self):
        try:
            return json.loads((self.root / 'hypr-screen-record/state.json').read_text())
        except FileNotFoundError:
            return {}

    def log(self, name):
        path = self.root / 'log'
        return [line[1:] for line in map(json.loads, path.read_text().splitlines()) if line[0] == name] if path.exists() else []

    def until(self, what):
        limit = time.time() + 8
        while not what():
            self.assertLess(time.time(), limit, self.state())
            time.sleep(.02)

    def recording(self):
        self.until(lambda: self.state().get('phase') == 'recording' and (self.root / 'ready').exists())

    def test_records_pauses_and_saves(self):
        process = self.start('--sound', '--microphone', '--cursor')
        self.recording()
        command = self.log('gpu-screen-recorder')[0]
        value = lambda flag: command[command.index(flag) + 1]
        self.assertEqual((value('-w'), value('-a'), value('-cursor')), ('eDP-1', 'default_output|default_input', 'yes'))
        self.assertTrue(value('-o').startswith(str(self.root / 'Videos/Screencasts')))
        self.until(lambda: self.log('systemd-inhibit'))
        self.assertIn('--what=idle:sleep', self.log('systemd-inhibit')[0])
        time.sleep(.3)
        self.run_script('pause')
        self.until(lambda: self.state()['phase'] == 'paused')
        before = self.state()['before']
        self.assertGreater(before, .25)
        self.run_script('pause')
        self.until(lambda: self.state()['phase'] == 'recording')
        self.assertEqual(self.state()['before'], before)
        self.until(lambda: self.log('gpu-screen-recorder').count(['pause']) == 2)
        self.run_script('stop')
        self.assertEqual(process.wait(8), 0)
        self.assertEqual(self.state()['phase'], 'idle')
        self.assertEqual(Path(self.state()['last']).read_text(), 'video')
        self.assertIn('Grabación guardada', self.log('notify-send')[0])

    def test_only_one_at_a_time(self):
        self.start()
        self.recording()
        self.assertNotIn('-a', self.log('gpu-screen-recorder')[0])
        self.assertEqual(self.run_script('start'), 1)
        self.assertEqual(self.run_script('check'), 0)
        self.assertEqual(self.state()['phase'], 'recording')
        self.run_script('stop')

    def test_an_area_or_a_window(self):
        (self.root / 'region').write_text('300x200+5+6')
        self.start('--area', '--keys')
        self.recording()
        self.assertEqual([self.state()[name] for name in ('region', 'keys', 'clicks')], ['300x200+5+6', True, False])
        command = self.log('gpu-screen-recorder')[0]
        self.assertEqual(command[:4], ['-w', 'region', '-region', '300x200+5+6'])
        # The screen in logical pixels and the windows in sight, not those of other workspaces.
        self.assertEqual((self.root / 'boxes').read_text(), '0,0 1280x720\n10,20 100x50\n')
        self.run_script('stop')

    def test_leaving_the_choice_records_nothing(self):
        self.assertEqual(self.start('--area').wait(8), 0)
        (self.root / 'wait').touch()
        process = self.start('--area')
        self.until(lambda: self.state().get('phase') == 'choosing' and len(self.log('slurp')) == 2)
        self.run_script('stop')
        self.assertEqual(process.wait(8), 0)
        self.assertEqual((self.state()['phase'], self.log('gpu-screen-recorder'), self.log('notify-send')), ('idle', [], []))

    def test_a_failure_is_told(self):
        (self.root / 'broken').touch()
        self.assertEqual(self.start('--english').wait(8), 1)
        self.assertEqual(self.state()['phase'], 'idle')
        self.assertEqual(self.log('notify-send')[0][-2:], ['Could not record the screen', 'no such monitor'])

    def test_a_recorder_that_dies_saves_and_leaves_nothing_stuck(self):
        process = self.start()
        self.recording()
        process.send_signal(signal.SIGKILL)
        process.wait()
        self.until(lambda: ['saved'] in self.log('gpu-screen-recorder'))
        self.assertEqual(self.state()['phase'], 'recording')
        self.run_script('stop')
        self.assertEqual(self.state()['phase'], 'idle')

    def test_the_wait_for_the_notification_can_be_ended(self):
        (self.root / 'wait').touch()
        process = self.start()
        self.recording()
        self.run_script('stop')
        self.until(lambda: self.log('notify-send'))
        self.assertEqual(self.state()['phase'], 'idle')
        process.terminate()
        self.assertEqual(process.wait(3), -signal.SIGTERM)

    def test_the_buttons_of_the_notification(self):
        (self.root / 'click').write_text('view')
        process = self.start()
        self.recording()
        self.run_script('stop')
        process.wait(8)
        self.until(lambda: self.log('xdg-open') == [[self.state()['last']]])
        self.run_script('reveal')
        self.assertIn(json.dumps([Path(self.state()['last']).as_uri()]), self.log('gdbus')[0])
        Path(self.state()['last']).unlink()
        self.run_script('check')
        self.assertEqual(self.state()['last'], '')


CONTROL = audio.HEAD + ''' name: "ScreenRecorderControl"
 QtObject { id: service; property bool busy: false; property bool active: false; property var state: ({}); property bool available: false; property string summary: "off"; property bool enabled: false; property string error: ""; property bool upgrading: false; property string barIcon: ""; property string barLabel: ""; property string tooltip: ""; property var status: ({icon: "wifi"}); property bool shown: false; function dataFor(id) { return {} } }
 QtObject { id: recorder; property bool active: false; property bool running: false; property bool paused: false; property string time: "0:11"; property string summary: "con sonido"; property int stops: 0; function stop() { stops++ } }
 StatusModules { id: status; x: 100; barWindow: bar; desktop: desktop; hub: null; network: service; updates: service; sunset: service; vpn: service; bluetooth: service; controlProvider: service; recorder: recorder }
 function settle() { waitForPolish(test); wait(40) }
 function keys() { return shown(status).map(c => c.reorderKey) }
 function slot() { return shown(status).find(c => c.reorderKey === "record") }
 function init() {
  ControlCenter.shown = ["vpn", "network-speed", "record", "updates", "volume", "clock"]; BarLayout.saved = []; SystemTray.list = [];
  recorder.active = recorder.running = recorder.paused = false; recorder.time = "0:11"; recorder.stops = 0; asks = "screenRecorderRequested"; asked.target = status; asked.clear(); settle();
 }
 function test_it_sits_left_of_the_updates() {
  compare(keys(), ["vpn", "network-speed", "record", "updates", "volume", "clock"]);
 }
 function test_a_click_opens_the_panel_and_then_stops() {
  mouseClick(slot(), 6, 8); compare(asked.count, 1); compare(recorder.stops, 0);
  recorder.active = recorder.running = true; settle(); compare(slot().control.label, "0:11");
  mouseClick(slot(), 6, 8); compare(asked.count, 1); compare(recorder.stops, 1);
  mouseClick(slot(), 6, 8, Qt.RightButton); compare(asked.count, 2); compare(recorder.stops, 1);
 }
 function test_the_time_does_not_move_the_bar() {
  for (const look of ["", "glass", "mix"]) {
   DesktopStyle.skyline = look !== ""; Appearance.barLook = look; recorder.active = recorder.running = true; recorder.time = "0:11"; settle();
   const wide = slot().width; recorder.time = "0:48"; settle(); compare(slot().width, wide, look); verify(wide >= slot().control.labelContentWidth - 1, look);
   recorder.active = recorder.running = false; settle(); verify(slot().width < wide, look);
  }
  DesktopStyle.skyline = false; Appearance.barLook = "";
 }
 function test_out_of_the_bar_it_shows_while_it_records() {
  ControlCenter.shown = ["vpn", "clock"]; settle(); compare(keys(), ["vpn", "clock"]);
  recorder.active = true; settle(); compare(keys(), ["vpn", "record", "clock"]);
 }
}
'''

I3 = audio.HEAD + ''' name: "ScreenRecorderControlI3"
 QtObject { id: recorder; property bool active: false; property bool running: active; property bool paused: false; property string time: "0:11" }
 I3Bar { id: i3; width: test.width; height: 24; barWindow: bar; desktop: desktop; capture: capture; recorder: recorder }
 readonly property Item row: i3.children.find(c => c.objectName === "i3-status")
 function test_a_block_that_stops_it_while_it_records() {
  I3StatusState.blocks = [{name: "memory", text: "M 1"}]; asks = "statusRequested"; asked.target = i3; waitForPolish(test); wait(40);
  compare(shown(row).map(c => c.reorderKey), ["i3:memory"]); recorder.active = true; waitForPolish(test); wait(40);
  compare(shown(row).map(c => c.reorderKey), ["i3:screen-recorder", "i3:memory"]); compare(shown(row)[0].control.shownText, "■ 0:11");
  mouseClick(shown(row)[0], 6, 8); compare(asked.signalArguments[0][0], "screen-recorder");
 }
}
'''

PANEL = '''import QtQuick
import QtTest
import "core"
import "panels"
TestCase {
 id: test; name: "ScreenRecorderPanel"; when: windowShown; visible: true; width: 400; height: 400
 QtObject { id: bar; property var screen: ({name: "eDP-1", width: 1366}); property int width: 1366; property int height: 24 }
 QtObject {
  id: recorder; property var options: ({area: false, sound: true, microphone: false, cursor: true}); property bool active: false; property bool running: active; property bool paused: false
  property string time: "0:07"; property string summary: ""; property string last: ""; property var calls: []
  function setOption(name, value) { options = Object.assign({}, options, {[name]: value}) }
  function start(output) { calls = calls.concat(["start " + output]) } function stop() { calls = calls.concat(["stop"]) } function pause() { calls = calls.concat(["pause"]) } function check() { calls = calls.concat(["check"]) }
 }
 ScreenRecorderPopup { id: popup; barWindow: bar; recorder: recorder; width: implicitWidth; height: implicitHeight }
 function find(item, name) { if (item.objectName === name && item.visible) return item; for (const child of item.children) { const found = find(child, name); if (found) return found } return null }
 function init() { recorder.active = recorder.paused = false; recorder.last = ""; recorder.calls = []; popup.visible = false; popup.visible = true; waitForPolish(test); wait(30) }
 function test_the_options_and_the_start() {
  compare(recorder.calls, ["check"]);
  mouseClick(find(popup, "recorder-microphone")); compare(recorder.options.microphone, true); mouseClick(find(popup, "recorder-sound")); compare(recorder.options.sound, false);
  mouseClick(find(popup, "recorder-start")); compare(recorder.calls, ["check", "start eDP-1"]); verify(!popup.visible);
 }
 function test_while_it_records() {
  const tall = popup.implicitHeight; recorder.active = true; waitForPolish(test); wait(30); verify(!find(popup, "recorder-start")); verify(popup.implicitHeight < tall);
  mouseClick(find(popup, "recorder-pause")); mouseClick(find(popup, "recorder-stop")); compare(recorder.calls, ["check", "pause", "stop"]);
 }
 function test_everything_fits() {
  const tall = popup.implicitHeight; recorder.last = "/video.mp4"; waitForPolish(test); wait(30); verify(popup.implicitHeight > tall);
 }
}
'''


def build_panel(root):
    tray.build(root)
    (root / 'panels').mkdir()
    shutil.copyfile(ROOT / 'panels/ScreenRecorderPopup.qml', root / 'panels/ScreenRecorderPopup.qml')
    for name in ('ChoiceChip', 'DesktopButton', 'SwitchRow', 'DesktopSwitch'):
        shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
    (root / 'widgets/Spot.qml').write_text('import QtQuick\nQtObject { property real x; property real y }\n')
    (root / 'widgets/Anchor.qml').write_text('import QtQuick\nQtObject { property var window; property Spot rect: Spot { } }\n')
    (root / 'widgets/AnimatedPopup.qml').write_text('import QtQuick\nItem { property color color; property Anchor anchor: Anchor { } }\n')
    (root / 'widgets/GlassSurface.qml').write_text('import QtQuick\nRectangle { }\n')
    (root / 'widgets/BarReveal.qml').write_text('import QtQuick\nItem { property bool shown }\n')
    look = root / 'core/Appearance.qml'
    extra = ''.join(f'property color {name}: "gray"; ' for name in ('control', 'divider', 'hairline', 'uiSelection', 'uiHover', 'uiControl', 'uiAccent', 'uiText', 'menuAccentInk'))
    look.write_text(look.read_text().replace('property int barControlHeight', extra + 'property int controlRadius: 6; property int barControlHeight'))
    theme = root / 'core/Theme.qml'
    theme.write_text(theme.read_text().replace('property bool busy', ''.join(f'property color {name}: "gray"; ' for name in ('selectionInk', 'accentHover', 'pressed', 'border')) + 'property color onAccent; property bool busy'))
    style = root / 'core/DesktopStyle.qml'
    style.write_text(style.read_text().replace('property bool i3: false', 'function popupY() { return 0 } property bool i3: false'))


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
class RecorderQmlTests(unittest.TestCase):
    run_qml = audio.RecordingControlTests.run_qml

    def test_status_modules(self):
        self.run_qml(tray.build, CONTROL)

    def test_i3(self):
        self.run_qml(audio.build_i3, I3)

    def test_panel(self):
        self.run_qml(build_panel, PANEL)


if __name__ == '__main__':
    unittest.main()
