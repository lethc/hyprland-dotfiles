"""A wallpaper's colours never glare: every hue gets the same perceived brightness."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import wallpaper_palette as palette
from oklch import oklch


def lightness(color):
    return oklch(*(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)))[0]


def chroma(color):
    return oklch(*(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)))[1]


class DarkPaletteTests(unittest.TestCase):
    def test_no_hue_makes_the_accent_brighter_than_the_cap(self):
        for hue in range(0, 360, 15):
            with self.subTest(hue=hue):
                colors = palette.roles('dark', hue / 360, 0.3, hue / 360, 0.72)
                self.assertLessEqual(lightness(colors['accent']), palette.DARK_ACCENT_LIGHTNESS + 0.01)
                self.assertLessEqual(chroma(colors['accent']), palette.DARK_ACCENT_CHROMA + 0.01)
                self.assertLessEqual(lightness(colors['accentHover']), palette.DARK_ACCENT_LIGHTNESS + 0.08)
                self.assertLessEqual(lightness(colors['selection']), palette.DARK_SELECTION_LIGHTNESS + 0.01)
                self.assertGreaterEqual(palette.contrast(colors['accent'], colors['background']), 4.5)

    def test_status_colours_are_capped_and_readable(self):
        colors = palette.roles('dark', 0.6, 0.3, 0.6, 0.72)
        for name in palette.STATUS_HUES:
            with self.subTest(name=name):
                self.assertLessEqual(lightness(colors[name]), palette.DARK_STATUS_LIGHTNESS + 0.01)
                self.assertGreaterEqual(palette.contrast(colors[name], colors['background']), 4.5)

    def test_colours_that_were_already_calm_are_left_alone(self):
        self.assertEqual(palette.calm('#e76a6a', palette.DARK_ACCENT_LIGHTNESS, palette.DARK_ACCENT_CHROMA), '#e76a6a')
        bright = palette.calm('#6ae76a', palette.DARK_ACCENT_LIGHTNESS)
        self.assertLessEqual(lightness(bright), palette.DARK_ACCENT_LIGHTNESS + 0.01)

    def test_the_light_palette_keeps_its_dark_accent(self):
        for hue in range(0, 360, 30):
            colors = palette.roles('light', hue / 360, 0.3, hue / 360, 0.72)
            self.assertLessEqual(lightness(colors['accent']), 0.6)


if __name__ == '__main__':
    unittest.main()
