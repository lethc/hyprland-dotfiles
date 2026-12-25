"""The wallpaper control opens the picker: every step from the click to the window is there."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


class WallpaperControlTests(unittest.TestCase):
    def test_the_click_reaches_the_picker(self):
        settings = (ROOT / 'panels/QuickSettings.qml').read_text()
        trigger = settings[settings.index('function trigger(id)'):settings.index('Timer {id:captureDelay')]
        # No case of its own: the default one closes the panel and asks the bar for it.
        self.assertNotIn('case "wallpaper"', trigger)
        self.assertRegex(trigger, r'default:\s+shown = false;\s+systemRequested\(id\);')
        popups = (ROOT / 'modules/bar/BarPopups.qml').read_text()
        start = popups.index('onSystemRequested: id =>')
        handler = popups[start:popups.index('onPowerRequested', start)]
        self.assertRegex(handler, r'id === "wallpaper"\) \{\s+popups\.toggleWallpaperPicker\(\);\s+return;')
        self.assertLess(handler.index('"wallpaper"'), handler.index('metricPopup(id)'))

    def test_it_closes_the_panel_it_was_opened_from(self):
        popups = (ROOT / 'modules/bar/BarPopups.qml').read_text()
        body = re.search(r'function toggleWallpaperPicker\(\) \{(.*?)\n    \}', popups, re.S).group(1)
        self.assertIn('quickSettings', body)


if __name__ == '__main__':
    unittest.main()
