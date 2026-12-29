"""The strip of workspaces at the side of a monitor."""
import os
from pathlib import Path
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class StageStripTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_logic(self):
        result = subprocess.run([RUNNER, '-input', ROOT / 'tests/qml/tst_stage_logic.qml'], text=True, capture_output=True,
                                timeout=60, env=dict(os.environ, QT_QPA_PLATFORM='offscreen'))
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_it_is_off_until_someone_turns_it_on(self):
        settings = (ROOT / 'core/AppearanceSettings.qml').read_text()
        self.assertIn('stageEnabled: snapshot.stageEnabled === true', settings)
        self.assertIn('stageState.enabled ? Quickshell.screens.filter', (ROOT / 'shell.qml').read_text())

    def test_the_bar_keeps_its_width(self):
        # Hyprland gives the edges from the lowest layer up: below the bar's, the strip would push it.
        self.assertIn('WlrLayer.Overlay', (ROOT / 'modules/stage/StageReservation.qml').read_text())
        self.assertIn('exclusionMode: ExclusionMode.Ignore', (ROOT / 'modules/stage/StageWindow.qml').read_text())

    def test_captures_are_not_rebuilt_while_a_window_closes(self):
        # A list of ScreencopyView over a plain array took the whole shell down.
        card = (ROOT / 'modules/stage/StageCard.qml').read_text()
        repeater = card[:card.index('ScreencopyView {')].rsplit('Repeater {', 1)[1]
        self.assertRegex(repeater, r'model: ScriptModel \{\s+values: card\.drawn')
        self.assertRegex((ROOT / 'modules/stage/StageWindow.qml').read_text(), r'model: ScriptModel \{\s+values: body\.visible \? strip\.names')
        self.assertIn('live: false', card)

    def test_every_way_to_turn_it_on(self):
        quick = (ROOT / 'panels/QuickSettings.qml').read_text()
        self.assertRegex(quick, r'case "stage":\s+AppearanceSettings\.setStageEnabled\(!AppearanceSettings\.stageEnabled\);')
        keys = (ROOT.parents[1] / 'config/keybind.lua').read_text()
        self.assertEqual(len(re.findall(r'^run\(.*ctrl \.\. " \+ E"', keys, re.M)), 1)
        self.assertIn('ipc .. "stage toggle"', keys)
        self.assertIn('stage-enabled', (ROOT / 'panels/settings/StagePage.qml').read_text())


if __name__ == '__main__':
    unittest.main()
