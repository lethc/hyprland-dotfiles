"""Measuring the wallpaper under a bar: awww's report, the strip of the image, its mean and spread."""
import importlib.util
import io
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

from PIL import Image

spec = importlib.util.spec_from_file_location('bar_backdrop', Path(__file__).parents[1] / 'scripts/bar-backdrop.py')
backdrop = importlib.util.module_from_spec(spec)
spec.loader.exec_module(backdrop)

QUERY = (': eDP-1: 1366x768, scale: 1, currently displaying: image: /home/u/Pictures/a, b.jpg\n'
         ': HDMI-A-1: 1920x1080, scale: 1, currently displaying: color: 202020\n'
         'not a monitor line\n')


class ParentTests(unittest.TestCase):
    def test_leaves_once_quickshell_is_gone(self):
        # The parent is 100 for two looks, then init adopts us: the loop must end by itself.
        parents = iter([100, 100, 100, 1])
        out = io.StringIO()
        with mock.patch.object(backdrop.os, 'getppid', lambda: next(parents)), \
                mock.patch.object(backdrop.subprocess, 'run', side_effect=OSError), \
                mock.patch.object(backdrop.time, 'sleep'), redirect_stdout(out):
            backdrop.main()
        self.assertEqual(out.getvalue().count('\n'), 1)  # one answer, the unchanged ones are not repeated


class QueryTests(unittest.TestCase):
    def test_parses_images_and_colours(self):
        outputs = backdrop.parse_query(QUERY)
        self.assertEqual([o['name'] for o in outputs], ['eDP-1', 'HDMI-A-1'])
        self.assertEqual((outputs[0]['width'], outputs[0]['height']), (1366, 768))
        self.assertEqual((outputs[0]['kind'], outputs[0]['value']), ('image', '/home/u/Pictures/a, b.jpg'))
        self.assertEqual((outputs[1]['kind'], outputs[1]['value']), ('color', '202020'))
        self.assertEqual(backdrop.parse_query(''), [])


class LuminanceTests(unittest.TestCase):
    def test_extremes_and_midpoint(self):
        self.assertAlmostEqual(backdrop.relative_luminance(0, 0, 0), 0)
        self.assertAlmostEqual(backdrop.relative_luminance(255, 255, 255), 1)
        # sRGB mid grey is about 0.21 in linear light, not 0.5.
        self.assertAlmostEqual(backdrop.relative_luminance(128, 128, 128), 0.2159, places=3)
        self.assertAlmostEqual(backdrop.color_luminance('#ffffff'), 1)
        self.assertAlmostEqual(backdrop.color_luminance('000000ff'), 0)

    def test_strip_of_a_wider_image_is_cropped_at_the_sides(self):
        # 4000x1000 on a 1000x500 output: scale 0.5, so 2000x500 is shown, 500 px cut from each side.
        left, top, right, bottom = backdrop.strip_box(4000, 1000, 1000, 500, strip=50)
        self.assertEqual((left, right), (1000, 3000))
        self.assertEqual((top, bottom), (0, 100))

    def test_strip_of_a_taller_image_skips_the_top(self):
        # 1000x4000 on 1000x500: scale 1, the middle 500 rows show; the strip is their first 50.
        left, top, right, bottom = backdrop.strip_box(1000, 4000, 1000, 500, strip=50)
        self.assertEqual((left, right), (0, 1000))
        self.assertEqual((top, bottom), (1750, 1800))

    def test_summary_gives_mean_and_the_ends_without_the_outliers(self):
        cells = [0.0] * 5 + [0.5] * 90 + [1.0] * 5   # 10% of the cells are left out at each end
        summary = backdrop.summarize(cells)
        self.assertAlmostEqual(summary['mean'], 0.5)
        self.assertEqual((summary['low'], summary['high']), (0.5, 0.5))
        uneven = backdrop.summarize([0.1] * 20 + [0.9] * 20)
        self.assertEqual((uneven['low'], uneven['high']), (0.1, 0.9))

    def test_light_top_over_dark_body_reads_light(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'sky.png'
            image = Image.new('RGB', (400, 300), (10, 10, 10))
            image.paste((250, 250, 250), (0, 0, 400, 40))
            image.save(path)
            summary = backdrop.image_summary(path, 400, 300)
            self.assertGreater(summary['mean'], 0.9)
            self.assertGreater(summary['low'], 0.9)
            # The same picture shown 100 rows lower in the image reads dark.
            dark = Image.new('RGB', (400, 300), (250, 250, 250))
            dark.paste((10, 10, 10), (0, 0, 400, 40))
            dark.save(path)
            self.assertLess(backdrop.image_summary(path, 400, 300)['mean'], 0.01)

    def test_a_sky_with_a_dark_frame_spreads_the_strip(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'frame.png'
            image = Image.new('RGB', (400, 300), (250, 250, 250))
            image.paste((20, 20, 20), (0, 0, 120, 300))   # the left 30%: a dark window frame
            image.save(path)
            summary = backdrop.image_summary(path, 400, 300)
            self.assertLess(summary['low'], 0.02)
            self.assertGreater(summary['high'], 0.9)
            self.assertTrue(0.55 < summary['mean'] < 0.8)

    def test_colour_wallpapers_are_even(self):
        self.assertEqual(backdrop.color_summary('ffffff'), {'mean': 1.0, 'low': 1.0, 'high': 1.0})

    def test_outputs_are_measured_once_per_file_and_size(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'w.png'
            Image.new('RGB', (64, 64), (255, 255, 255)).save(path)
            backdrops = backdrop.Backdrops()
            query = f': eDP-1: 64x64, scale: 1, currently displaying: image: {path}\n: DP-2: 10x10, scale: 1, currently displaying: image: /missing.png\n'
            self.assertEqual(backdrops.read(query), {'eDP-1': {'mean': 1.0, 'low': 1.0, 'high': 1.0, 'image': str(path)}})  # the unreadable wallpaper has no value
            self.assertEqual(len(backdrops.cache), 1)
            backdrops.read(query)
            self.assertEqual(len(backdrops.cache), 1)
            Image.new('RGB', (64, 64), (0, 0, 0)).save(path)  # a new file under the same name is measured again
            self.assertEqual(backdrops.read(query), {'eDP-1': {'mean': 0.0, 'low': 0.0, 'high': 0.0, 'image': str(path)}})


if __name__ == '__main__':
    unittest.main()
