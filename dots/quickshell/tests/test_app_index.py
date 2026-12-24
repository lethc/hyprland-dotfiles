"""The launcher's A–Z index: mouse on the letter reel, saved order and the full catalogue."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

REEL = '''import QtQuick
import QtTest
import "panels"
TestCase {
 id: test; name: "LetterReel"; when: windowShown; visible: true; width: 200; height: 392
 LetterReel {
  id: reel; x: 150; height: 392; names: ["Ark", "Dolphin", "Foot", "Meld", "Steam", "Zen", "Zoom"]
  ink: "white"; inkMuted: "gray"; inkAccent: "blue"; selFill: "navy"; uiFont: "sans"
  onPicked: letter => current = letter
 }
 SignalSpy { id: picks; target: reel; signalName: "picked" }
 readonly property real middle: reel.height / 2
 function all() { const got = []; for (let i = 0; i < picks.count; i++) got.push(picks.signalArguments[i][0]); return got.join("") }
 function start(letter) { mouseMove(test, 5, 5); reel.current = letter; tryVerify(() => reel.position === reel.goal); picks.clear() }
 function test_a_click_on_a_neighbour_goes_there() {
  compare(reel.letters.join(""), "ADFMSZ"); start("F");
  mouseClick(reel, 24, middle + reel.pitch); compare(all(), "M"); tryCompare(reel, "position", 3);
  mouseClick(reel, 24, middle - 2 * reel.pitch); compare(all(), "MD"); tryCompare(reel, "position", 1);
  mouseClick(reel, 24, middle); compare(all(), "MD");
  mouseClick(reel, 24, middle - 3 * reel.pitch); compare(all(), "MD");
 }
 function test_the_wheel_goes_letter_by_letter_and_stops_at_the_ends() {
  start("M"); mouseWheel(reel, 24, 50, 0, -120); compare(all(), "S");
  mouseWheel(reel, 24, 50, 0, -40); compare(all(), "S");
  mouseWheel(reel, 24, 50, 0, -80); compare(all(), "SZ");
  mouseWheel(reel, 24, 50, 0, -120); compare(all(), "SZ");
  mouseWheel(reel, 24, 50, 0, 240); compare(all(), "SZM");
 }
 function test_dragging_follows_the_hand_and_settles_on_a_letter() {
  start("D"); mousePress(reel, 24, middle);
  mouseMove(reel, 24, middle - 3); verify(!reel.dragging);
  mouseMove(reel, 24, middle - 20); verify(reel.dragging); fuzzyCompare(reel.position, 1 + 20 / reel.pitch, .001); compare(all(), "");
  for (let y = 25; y <= 105; y += 10) mouseMove(reel, 24, middle - y);
  compare(all(), "FM"); verify(reel.position > 3.2);
  mouseRelease(reel, 24, middle - 105); verify(!reel.dragging); compare(all(), "FM"); tryCompare(reel, "position", 3);
 }
 function test_dragging_stops_at_the_ends() {
  start("S"); mousePress(reel, 24, middle); mouseMove(reel, 24, middle - 30); mouseMove(reel, 24, middle - 2000);
  compare(reel.position, 5); mouseRelease(reel, 24, middle - 2000); compare(reel.current, "Z");
 }
 function test_from_another_order_the_first_notch_opens_the_first_letter() {
  start(""); compare(reel.position, 0); mouseWheel(reel, 24, 50, 0, -120); compare(all(), "A");
  start(""); mouseClick(reel, 24, middle); compare(all(), "A");
  start(""); mouseClick(reel, 24, middle + 2 * reel.pitch); compare(all(), "F");
 }
 function test_the_whole_alphabet_goes_round_by_the_short_way() {
  const few = reel.names; reel.names = "ABCDEFGHIJKLMNOPQRSTVWXYZ".split(""); verify(reel.endless);
  start("A"); const turn = reel.letters.length, base = reel.position;
  mouseWheel(reel, 24, 50, 0, 120); compare(all(), "Z"); tryCompare(reel, "position", base - 1); compare(reel.at(middle + reel.pitch), 0);
  mouseClick(reel, 24, middle + 2 * reel.pitch); compare(all(), "ZB"); tryCompare(reel, "position", base + 1);
  start("Y"); const from = reel.position; mousePress(reel, 24, middle);
  for (let y = 10; y <= 140; y += 10) mouseMove(reel, 24, middle - y);
  mouseRelease(reel, 24, middle - 140); compare(all(), "ZAB"); tryCompare(reel, "position", from + 3);
  reel.names = few; verify(!reel.endless); compare(reel.goal, reel.index);
 }
 function test_closing_the_launcher_leaves_the_reel_usable() {
  const few = reel.names; reel.names = "ABCDEFGHIJKLMNOPQRSTVWXYZ".split(""); start("");
  for (const height of [0, -100]) {
   reel.names = []; reel.height = height; reel.current = "M"; reel.current = ""; compare(reel.goal, 0);
   reel.height = 392; reel.names = "ABCDEFGHIJKLMNOPQRSTVWXYZ".split(""); tryVerify(() => reel.position === reel.goal);
   start(""); mouseWheel(reel, 24, 50, 0, -120); mouseWheel(reel, 24, 50, 0, -120); compare(all(), "AB"); compare(reel.goal, reel.index);
  }
  reel.names = few; reel.current = "";
 }
 function test_it_follows_the_list() { start("A"); reel.current = "S"; tryCompare(reel, "position", 4); compare(picks.count, 0) }
}
'''


class AppIndexTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_reel_mouse(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('core', 'panels', 'services'):
                (root / name).mkdir()
            shutil.copyfile(ROOT / 'panels/LetterReel.qml', root / 'panels/LetterReel.qml')
            shutil.copyfile(ROOT / 'services/AppIndexLogic.js', root / 'services/AppIndexLogic.js')
            stubs = {'DesktopStyle': 'property bool i3: false; property bool kali: false'}
            for name, body in stubs.items():
                (root / f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in stubs))
            (root / 'tst_reel.qml').write_text(REEL)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_reel.qml')], capture_output=True, text=True,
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
