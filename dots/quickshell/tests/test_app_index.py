"""The launcher's A–Z index: mouse on the rail, saved order and the full catalogue."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

RAIL = '''import QtQuick
import QtTest
import "panels"
TestCase {
 id: test; name: "LetterRail"; when: windowShown; visible: true; width: 200; height: 416
 LetterRail {
  id: rail; x: 150; height: 416; names: ["Ark", "Dolphin", "Meld", "Zen"]
  ink: "white"; inkMuted: "gray"; inkAccent: "blue"; selFill: "navy"; bubbleFill: "blue"; uiFont: "sans"
  onPicked: letter => current = letter
 }
 SignalSpy { id: picks; target: rail; signalName: "picked" }
 function middle(letter) { return (rail.letters.indexOf(letter) + .5) * rail.step }
 function all() { const got = []; for (let i = 0; i < picks.count; i++) got.push(picks.signalArguments[i][0]); return got.join("") }
 function init() { mouseMove(test, 5, 5); rail.current = ""; picks.clear(); }
 function test_a_click_picks_the_letter_or_the_nearest() {
  mouseClick(rail, 13, middle("M")); compare(all(), "M");
  mouseClick(rail, 13, middle("B")); compare(all(), "MD");
  mouseClick(rail, 13, middle("M")); mouseClick(rail, 13, middle("M")); compare(all(), "MDMM");
 }
 function test_dragging_picks_each_letter_once() {
  mousePress(rail, 13, middle("A"));
  for (const letter of ["B", "C", "D", "D", "M", "Z"]) mouseMove(rail, 13, middle(letter));
  mouseMove(rail, 13, 900); mouseRelease(rail, 13, 900);
  compare(all(), "ADMZ");
 }
 function test_only_a_press_picks_while_the_pointer_passes() {
  mouseMove(rail, 13, middle("M")); compare(rail.pointed, "M"); compare(picks.count, 0);
  mouseMove(test, 5, 5); compare(rail.pointed, "");
 }
 function test_the_wheel_goes_letter_by_letter() {
  rail.current = "D"; mouseWheel(rail, 13, 50, 0, -120); compare(all(), "M");
  mouseWheel(rail, 13, 50, 0, -40); compare(all(), "M");
  mouseWheel(rail, 13, 50, 0, -80); compare(all(), "MZ");
  mouseWheel(rail, 13, 50, 0, 120); compare(all(), "MZM");
 }
}
'''


class AppIndexTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_rail_mouse(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ('core', 'panels', 'services'):
                (root / name).mkdir()
            shutil.copyfile(ROOT / 'panels/LetterRail.qml', root / 'panels/LetterRail.qml')
            shutil.copyfile(ROOT / 'services/AppIndexLogic.js', root / 'services/AppIndexLogic.js')
            stubs = {'DesktopStyle': 'property bool i3: false', 'Theme': 'property color onAccent: "black"'}
            for name, body in stubs.items():
                (root / f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in stubs))
            (root / 'tst_rail.qml').write_text(RAIL)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_rail.qml')], capture_output=True, text=True,
                                    timeout=30, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'})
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
