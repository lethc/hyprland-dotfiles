"""The bar's recording control: beside the volume while something records audio, in every style."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests import test_tray_arrow as tray

ROOT, RUNNER = tray.ROOT, tray.RUNNER

HEAD = '''import QtQuick
import QtTest
import "core"
import "bar"
TestCase {
 id: test; when: windowShown; visible: true; width: 900; height: 60
 QtObject { id: bar; property var screen: ({name: "eDP-1"}); property var monitor: null; property bool isFocused: true; property int width: 1366; property Item contentItem: test }
 QtObject { id: desktop; property string audioIcon: "volume_up"; property var audioStatus: ({percentage: 5}); property string memory: "1"; property string cpu: "1"; property var disk: null; property var networkTraffic: null; property var metricHistory: ({download: [], upload: []}) }
 QtObject { id: capture; property var recorders: []; readonly property bool recording: recorders.length > 0 }
 SignalSpy { id: asked; signalName: test.asks }
 property string asks: ""
 function shown(surface) { return surface.children.filter(c => c.reorderKey !== undefined && c.visible).sort((a, b) => a.x - b.x) }
'''

STATUS = HEAD + ''' name: "RecordingControl"
 QtObject { id: service; property bool busy: false; property bool active: false; property var state: ({}); property bool available: false; property string summary: "off"; property bool enabled: false; property string error: ""; property bool upgrading: false; property string barIcon: ""; property string barLabel: ""; property string tooltip: ""; property var status: ({icon: "wifi"}); property bool shown: false; function dataFor(id) { return {} } }
 StatusModules { id: status; x: 100; barWindow: bar; desktop: desktop; hub: null; network: service; updates: service; sunset: service; vpn: service; bluetooth: service; controlProvider: service; capture: capture }
 function settle() { waitForPolish(test); wait(40) }
 function keys() { return shown(status).map(c => c.reorderKey) }
 function slot() { return shown(status).find(c => c.reorderKey === "recording") }
 function init() {
  ControlCenter.shown = ["vpn", "volume", "network", "clock"]; BarLayout.saved = []; BarLayout.moved = []; BarLayout.unlocked = false; SystemTray.list = [];
  capture.recorders = [{appName: "Zen"}]; asks = "recordingRequested"; asked.target = status; asked.clear(); settle();
 }
 function test_only_while_something_records() {
  compare(keys(), ["vpn", "volume", "recording", "network", "clock"]); verify(slot().control.tooltipText.endsWith("Zen"));
  capture.recorders = [{appName: "Zen", pages: "Meet"}]; verify(slot().control.tooltipText.endsWith("Zen (Meet)"));
  capture.recorders = []; settle(); compare(keys(), ["vpn", "volume", "network", "clock"]);
 }
 function test_it_follows_the_volume_wherever_it_is() {
  BarLayout.saved = ["volume", "vpn", "clock", "network"]; settle(); compare(keys().slice(0, 3), ["volume", "recording", "vpn"]);
  BarLayout.saved = ["vpn", "network", "clock", "volume"]; settle(); compare(keys().slice(-2), ["volume", "recording"]);
  BarLayout.saved = []; ControlCenter.shown = ["vpn", "network", "clock"]; settle(); compare(keys(), ["vpn", "recording", "network", "clock"]);
  ControlCenter.shown = []; settle(); compare(keys(), ["recording"]);
 }
 function test_every_look_draws_it_selected_and_blinking() {
  for (const look of ["", "glass", "islands", "mix"]) {
   DesktopStyle.skyline = look !== ""; Appearance.barLook = look; settle();
   const tile = slot().control, plate = tile.children.find(c => c.filled !== undefined);
   compare(keys().indexOf("recording"), keys().indexOf("volume") + 1, look);
   compare(tile.icon, "mic"); compare(tile.ink, Theme.accent); verify(tile.active);
   compare(look ? plate.base : tile.color, Appearance.barActive, look);
   tryVerify(() => tile.opacity < .6); tryVerify(() => tile.opacity > .9);
  }
  DesktopStyle.skyline = false; Appearance.barLook = "";
 }
 function test_a_click_asks_for_the_popup() {
  mouseClick(slot(), 6, 8); compare(asked.count, 1); compare(asked.signalArguments[0][0], slot().control);
 }
 function test_editing_the_bar_never_saves_or_moves_it() {
  BarLayout.unlocked = true; settle(); compare(keys().indexOf("recording"), 2);
  mouseClick(slot(), 6, 8); compare(asked.count, 1);
  status.drop("vpn", slot().x + 1); tryVerify(() => BarLayout.moved.length > 0); verify(!BarLayout.moved.includes("recording"));
  verify(!BarLayout.preview.some(item => item.key === "recording"));
 }
}
'''

I3 = HEAD + ''' name: "RecordingControlI3"
 I3Bar { id: i3; width: test.width; height: 24; barWindow: bar; desktop: desktop; capture: capture }
 readonly property Item row: i3.children.find(c => c.objectName === "i3-status")
 function settle() { waitForPolish(test); wait(40) }
 function keys() { return shown(row).map(c => c.reorderKey) }
 function slot() { return shown(row).find(c => c.reorderKey === "i3:recording") }
 function init() {
  BarLayout.saved = []; BarLayout.moved = []; BarLayout.unlocked = false; SystemTray.list = [{id: "a", title: ""}];
  I3StatusState.blocks = [{name: "memory", text: "M 1"}, {name: "volume", text: "V %volume"}, {name: "tztime", text: "10:00"}];
  capture.recorders = [{appName: "Zen"}]; asks = "statusRequested"; asked.target = i3; asked.clear(); settle();
 }
 function test_it_sits_after_the_volume_block() {
  compare(keys(), ["i3:memory", "i3:volume", "i3:recording", "i3:tztime", "tray:a%3A"]);
  const before = shown(row)[1]; compare(slot().x - before.x - before.width, 13);
  capture.recorders = []; settle(); compare(keys(), ["i3:memory", "i3:volume", "i3:tztime", "tray:a%3A"]);
 }
 function test_without_a_volume_block_it_goes_before_the_tray() {
  I3StatusState.blocks = [{name: "memory", text: "M 1"}]; settle(); compare(keys(), ["i3:memory", "i3:recording", "tray:a%3A"]);
 }
 function test_it_blinks_and_a_click_asks_for_the_popup() {
  const block = slot().control; tryVerify(() => block.opacity < .6); tryVerify(() => block.opacity > .9);
  mouseClick(slot(), 6, 8); compare(asked.count, 1); compare(asked.signalArguments[0][0], "recording");
 }
 function test_editing_never_saves_it() {
  BarLayout.unlocked = true; settle(); i3.children.find(c => c.objectName === "i3-status").drop("i3:memory", slot().x + 1);
  tryVerify(() => BarLayout.moved.length > 0); verify(!BarLayout.moved.includes("i3:recording"));
 }
}
'''


def build_i3(root):
    tray.build(root)
    colors = '({background: "black", statusline: "white", separator: "gray", good: "lime", degraded: "yellow", bad: "red", arrow: "blue", focused: {}, active: {}, inactive: {}, urgent: {}})'
    style = root / 'core/DesktopStyle.qml'
    style.write_text(style.read_text().replace('property bool i3: false', f'property bool i3: true; property string monoFont: "monospace"; property var i3Colors: {colors}'))
    look = root / 'core/Appearance.qml'
    look.write_text(look.read_text().replace('property int barControlHeight', 'property int barHeight: 24; property int barControlHeight'))
    (root / 'core/I3StatusState.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var blocks: [] }\n')
    (root / 'core/Hyprland.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var workspaces: ({values: []}) }\n')
    with (root / 'core/qmldir').open('a') as names:
        names.write('singleton I3StatusState 1.0 I3StatusState.qml\nsingleton Hyprland 1.0 Hyprland.qml\n')
    (root / 'bar/I3TrayIcon.qml').write_text((root / 'bar/TrayItem.qml').read_text())
    shutil.copyfile(ROOT / 'modules/bar/I3Logic.js', root / 'bar/I3Logic.js')
    for name in ('I3Bar', 'I3Block'):
        source = (ROOT / f'modules/bar/{name}.qml').read_text()
        for line in ('import Quickshell\n', 'import Quickshell.Hyprland\n', 'import Quickshell.Services.SystemTray\n', 'import "../../services"\n'):
            source = source.replace(line, '')
        source = source.replace('"../../', '"../').replace('model: SystemTray.items\n', 'model: SystemTray.items.values\n')
        (root / f'bar/{name}.qml').write_text(source)


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
class RecordingControlTests(unittest.TestCase):
    def run_qml(self, build, test):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            build(root)
            (root / 'tst_recording.qml').write_text(test)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_recording.qml')], text=True, capture_output=True, timeout=40,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)

    def test_status_modules(self):
        self.run_qml(tray.build, STATUS)

    def test_i3(self):
        self.run_qml(build_i3, I3)


if __name__ == '__main__':
    unittest.main()
