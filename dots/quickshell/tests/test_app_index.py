"""The launcher's A–Z index: mouse on the letter tab, saved order and the full catalogue."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

TAB = '''import QtQuick
import QtTest
import "panels"
TestCase {
 id: test; name: "LetterTab"; when: windowShown; visible: true; width: 200; height: 344
 LetterTab {
  id: edge; x: 160; height: 344; names: ["Ark", "Dolphin", "Foot", "Meld", "Steam", "Zen", "Zoom"]
  ink: "white"; inkMuted: "gray"; inkAccent: "blue"; selFill: "navy"; restFill: "gray"; uiFont: "sans"
  onPicked: letter => current = letter
 }
 SignalSpy { id: picks; target: edge; signalName: "picked" }
 function middle(letter) { return edge.letters.indexOf(letter) * edge.pace + edge.tabHeight / 2 }
 function all() { const got = []; for (let i = 0; i < picks.count; i++) got.push(picks.signalArguments[i][0]); return got.join("") }
 function start(letter) { mouseMove(test, 5, 5); edge.current = letter; tryVerify(() => edge.position === edge.index); picks.clear() }
 function test_the_tab_travels_the_whole_edge() {
  compare(edge.letters.join(""), "ADFMSZ"); start("A"); compare(edge.tabTop, 0);
  start("Z"); compare(edge.tabTop + edge.tabHeight, edge.height);
 }
 function test_a_click_on_the_edge_goes_to_that_letter() {
  start("A"); mouseMove(edge, 20, middle("M")); mouseClick(edge, 20, middle("M")); compare(all(), "M"); tryCompare(edge, "position", 3);
  mouseClick(edge, 20, middle("M")); compare(all(), "M");
  mouseClick(edge, 20, 343); compare(all(), "MZ"); tryCompare(edge, "position", 5);
 }
 function test_dragging_the_tab_follows_the_hand_and_settles() {
  start("D"); const y = middle("D") + 10; mousePress(edge, 20, y);
  mouseMove(edge, 20, y + 2); verify(!edge.dragging);
  mouseMove(edge, 20, y + 20); verify(edge.dragging); fuzzyCompare(edge.position, 1 + 20 / edge.pace, .001); compare(all(), "");
  for (let d = 30; d <= 140; d += 10) mouseMove(edge, 20, y + d);
  compare(all(), "FM"); mouseRelease(edge, 20, y + 140); verify(!edge.dragging); tryCompare(edge, "position", 3);
 }
 function test_dragging_stops_at_the_ends_and_outside_the_window() {
  start("S"); mousePress(edge, 20, middle("S")); mouseMove(edge, 20, middle("S") + 30); mouseMove(edge, -90, 3000);
  compare(edge.position, 5); mouseMove(edge, 20, -3000); compare(edge.position, 0); mouseRelease(edge, 20, -3000); compare(edge.current, "A");
 }
 function test_a_press_on_the_edge_can_be_dragged_on() {
  start("A"); mousePress(edge, 20, middle("M")); compare(all(), "M");
  mouseMove(edge, 20, middle("M") + 20); mouseMove(edge, 20, middle("S")); compare(all(), "MS"); mouseRelease(edge, 20, middle("S")); tryCompare(edge, "position", 4);
 }
 function test_the_wheel_goes_letter_by_letter_and_stops_at_the_ends() {
  start("M"); mouseWheel(edge, 20, 50, 0, -120); compare(all(), "S");
  mouseWheel(edge, 20, 50, 0, -40); compare(all(), "S");
  mouseWheel(edge, 20, 50, 0, -80); compare(all(), "SZ");
  mouseWheel(edge, 20, 50, 0, -120); compare(all(), "SZ");
  mouseWheel(edge, 20, 50, 0, 240); compare(all(), "SZM");
 }
 function test_from_another_order_it_opens_the_first_letter() {
  start(""); mouseWheel(edge, 20, 50, 0, -120); compare(all(), "A");
  start(""); mouseClick(edge, 20, 20); compare(all(), "A");
  start(""); mouseClick(edge, 20, middle("F")); compare(all(), "F");
 }
 function test_closing_the_launcher_leaves_it_usable() {
  const names = edge.names;
  for (const height of [0, -100]) {
   edge.names = []; edge.height = height; edge.current = "M"; edge.current = ""; mouseWheel(test, 5, 5, 0, -120);
   edge.height = 344; edge.names = names; start(""); compare(edge.tabTop, 0);
   mouseWheel(edge, 20, 50, 0, -120); mouseWheel(edge, 20, 50, 0, -120); compare(all(), "AD");
  }
 }
 function test_it_follows_the_list() { start("A"); edge.current = "S"; tryCompare(edge, "position", 4); compare(picks.count, 0) }
}
'''


class AppIndexTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_tab_mouse(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('core', 'panels', 'services'):
                (root / name).mkdir()
            shutil.copyfile(ROOT / 'panels/LetterTab.qml', root / 'panels/LetterTab.qml')
            shutil.copyfile(ROOT / 'services/AppIndexLogic.js', root / 'services/AppIndexLogic.js')
            stubs = {'DesktopStyle': 'property bool i3: false; property bool kali: false',
                     'Theme': 'function alpha(color, value) { return Qt.rgba(color.r, color.g, color.b, value) }'}
            for name, body in stubs.items():
                (root / f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in stubs))
            (root / 'tst_tab.qml').write_text(TAB)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_tab.qml')], capture_output=True, text=True,
                                    timeout=60, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_the_order_is_saved_with_the_pins(self):
        state = (ROOT / 'services/LauncherState.qml').read_text()
        saved = state[state.index('function save()'):state.index('function togglePin')]
        for key in ('pins: pins', 'usage: usage', 'alphabetical: alphabetical'):
            self.assertIn(key, saved)
        self.assertIn('state.alphabetical = data.alphabetical === true;', state)

    def test_apps_mode_lists_every_application(self):
        source = (ROOT / 'panels/AppLauncher.qml').read_text()
        apps = source[source.index('apps=mode === "apps"'):]
        self.assertNotIn('slice', apps[:apps.index('\n')])


if __name__ == '__main__':
    unittest.main()
