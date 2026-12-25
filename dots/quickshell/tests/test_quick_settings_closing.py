"""Quick settings closes with `shown`; assigning `visible` would leave it shut until a reload."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


class QuickSettingsClosingTests(unittest.TestCase):
    def test_nothing_breaks_the_binding_that_opens_it(self):
        panel = (ROOT / 'panels/QuickSettings.qml').read_text()
        self.assertIn('visible: shown || closeHold.running', panel)
        self.assertEqual(re.findall(r'(?<![\w.])(?:panel\.)?visible\s*=(?!=).*', panel), [])
        for path in ROOT.rglob('*.qml'):
            self.assertNotRegex(path.read_text(), r'quickSettings\.visible\s*=(?!=)', path)

    def test_the_capture_waits_for_the_panel_to_leave(self):
        panel = (ROOT / 'panels/QuickSettings.qml').read_text()
        self.assertRegex(panel, r'case "screenshot":\s+shown = false;\s+captureDelay\.restart\(\);')
        self.assertIn('id:captureDelay;interval:closeHold.interval + ', panel)


if __name__ == '__main__':
    unittest.main()
