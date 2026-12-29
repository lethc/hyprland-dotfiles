"""The level of the volume and the brightness: what it shows, where, for how long and its sound."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
STUBS = {
    'core/Theme.qml': 'property color text: "black"; property color muted: "gray"; property color accent: "blue"; property color orange: "orange"',
    'core/DesktopStyle.qml': 'property bool i3: false; property bool kali: false',
    'core/Appearance.qml': 'property string uiFont: "sans"; property color divider: "silver"',
    'core/AppearanceSettings.qml': 'property bool volumeSound: true',
    'core/Paths.qml': 'property string volumeSound: "/step.wav"',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "services"
import "panels"
TestCase {
 id: test; name: "LevelOsd"; when: windowShown; visible: true; width: 200; height: 260
 QtObject { id: desktop; signal volumeStepped; property var audioStatus: ({percentage: 40, muted: false}); property string audioIcon: "volume_down" }
 QtObject { id: sunset; signal stepped; property int brightness: 70 }
 QtObject { id: light; signal stepped(string name); function level(name) { return 45 } }
 OsdState { id: state; desktop: desktop; sunset: sunset; light: light }
 LevelOsd { id: laptop; state: state; outputName: "eDP-1"; width: implicitWidth; height: implicitHeight }
 LevelOsd { id: external; state: state; outputName: "HDMI-A-1"; width: implicitWidth; height: implicitHeight }
 function init() { state.shown = false; state.soundedAt = 0; Quickshell.calls = []; AppearanceSettings.volumeSound = true; desktop.audioStatus = {percentage: 40, muted: false}; tryCompare(laptop, "visible", false); tryCompare(external, "visible", false) }
 function fill(panel) { return findChild(panel, "osd-fill") }
 function test_the_level_rises_and_falls_on_the_focused_monitor() {
  desktop.volumeStepped(); verify(external.visible); verify(!laptop.visible);
  compare(findChild(external, "osd-number").text, "40"); compare(findChild(external, "osd-icon").text, "volume_down");
  tryCompare(fill(external), "height", Math.round(136 * .4));
  desktop.audioStatus = {percentage: 90, muted: false}; tryCompare(fill(external), "height", Math.round(136 * .9));
  desktop.audioStatus = {percentage: 10, muted: false}; tryCompare(fill(external), "height", Math.round(136 * .1));
  desktop.audioStatus = {percentage: 120, muted: false}; tryCompare(fill(external), "height", 136); compare(fill(external).color, Theme.orange);
 }
 function test_it_goes_away_and_each_step_keeps_it() {
  desktop.volumeStepped(); wait(900); desktop.volumeStepped(); wait(900); verify(state.shown);
  tryCompare(state, "shown", false, 1500); tryCompare(external, "visible", false, 1000);
 }
 function test_sound_of_each_step() {
  desktop.volumeStepped(); compare(Quickshell.calls.length, 1); verify(Quickshell.calls[0].includes("/step.wav")); verify(Quickshell.calls[0].includes("Notification"));
  desktop.volumeStepped(); compare(Quickshell.calls.length, 1); // a held key does not pile them up
  wait(110); desktop.volumeStepped(); compare(Quickshell.calls.length, 2);
  wait(110); desktop.audioStatus = {percentage: 40, muted: true}; desktop.volumeStepped(); compare(Quickshell.calls.length, 2); verify(state.muted);
  desktop.audioStatus = {percentage: 40, muted: false}; AppearanceSettings.volumeSound = false; desktop.volumeStepped(); compare(Quickshell.calls.length, 2); verify(state.shown);
 }
 function test_without_an_output_nothing_shows() { desktop.audioStatus = null; desktop.volumeStepped(); verify(!state.shown); compare(Quickshell.calls.length, 0) }
 function test_brightness_shows_on_the_screen_it_changes_and_is_silent() {
  state.showBrightness(60); verify(laptop.visible); verify(!external.visible); compare(findChild(laptop, "osd-number").text, "60"); compare(findChild(laptop, "osd-icon").text, "brightness_6");
  sunset.stepped(); verify(external.visible); compare(findChild(external, "osd-number").text, "70"); compare(findChild(external, "osd-icon").text, "light_mode");
  light.stepped("eDP-1"); verify(laptop.visible); compare(findChild(laptop, "osd-number").text, "45"); light.stepped("HDMI-A-1"); verify(external.visible); compare(findChild(external, "osd-icon").text, "brightness_6");
  compare(Quickshell.calls.length, 0);
 }
}
'''


class LevelOsdTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_level(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('core', 'services', 'panels', 'widgets'):
                (root / name).mkdir()
            for name, body in STUBS.items():
                (root / name).write_text('pragma Singleton\nimport QtQuick\nQtObject { ' + body + ' }\n')
            shell = 'pragma Singleton\nimport QtQuick\nQtObject { property var calls: []; property var screens: [{name: "HDMI-A-1"}, {name: "eDP-1"}]; function execDetached(c) { calls = calls.concat([c]) } }\n'
            (root / 'core/Quickshell.qml').write_text(shell)
            (root / 'core/Hyprland.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var focusedMonitor: ({name: "HDMI-A-1"}) }\n')
            names = [Path(name).stem for name in STUBS] + ['Quickshell', 'Hyprland']
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in names))
            (root / 'services/Scope.qml').write_text('import QtQuick\nItem {}\n')
            (root / 'panels/PanelWindow.qml').write_text('import QtQuick\nItem {}\n')
            (root / 'widgets/GlassSurface.qml').write_text('import QtQuick\nRectangle {}\n')
            for name in ('services/OsdState.qml', 'panels/LevelOsd.qml'):
                lines = (ROOT / name).read_text().splitlines(True)
                skip = ('import Quickshell', '    WlrLayershell.', '    exclusionMode', '    color: "transparent"', '    mask:', '    anchors.right: true', '    margins.')
                (root / name).write_text(''.join(line for line in lines if not line.startswith(skip)))
            (root / 'tst_level.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_level.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, capture_output=True, text=True, timeout=40)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
