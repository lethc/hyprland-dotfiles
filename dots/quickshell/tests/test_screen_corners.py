"""Which monitors show a window that fills the screen with rounded corners (scripts/screen-corners.py)."""
import importlib.util
import io
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

spec = importlib.util.spec_from_file_location('screen_corners', Path(__file__).parents[1] / 'scripts/screen-corners.py')
corners = importlib.util.module_from_spec(spec)
spec.loader.exec_module(corners)

FULL = 'geometry-snap-cell-0.00000000000000000_0.00000000000000000_1.00000000000000000_1.00000000000000000'
HALF = 'geometry-snap-cell-0.00000000000000000_0.00000000000000000_0.50000000000000000_1.00000000000000000'
MONITORS = [
    {'name': 'HDMI-A-1', 'id': 1, 'activeWorkspace': {'name': '1'}, 'specialWorkspace': {'name': ''}},
    {'name': 'eDP-1', 'id': 0, 'activeWorkspace': {'name': 'K:extra'}, 'specialWorkspace': {'name': 'special:notes'}},
]


def client(tags, **over):
    base = {'mapped': True, 'hidden': False, 'floating': True, 'fullscreen': 0, 'monitor': 1,
            'workspace': {'name': '1'}, 'tags': tags}
    base.update(over)
    return base


class ZoneTests(unittest.TestCase):
    def test_reads_the_cell_tag(self):
        self.assertEqual(corners.tag_zone(FULL), [0, 0, 1, 1])
        self.assertEqual(corners.tag_zone(HALF), [0, 0, .5, 1])
        self.assertIsNone(corners.tag_zone('geometry-snap-flush'))
        self.assertIsNone(corners.tag_zone('geometry-snap-cell-a_b_c_d'))
        self.assertIsNone(corners.tag_zone('geometry-snap-cell-1_2_3'))

    def test_only_the_whole_area_counts(self):
        self.assertTrue(corners.is_whole_area([0, 0, 1, 1]))
        self.assertFalse(corners.is_whole_area([0, 0, .5, 1]))
        self.assertFalse(corners.is_whole_area(None))


class CoveredTests(unittest.TestCase):
    def test_rounded_full_window_covers_its_monitor_only(self):
        result = corners.covered([client([FULL, 'geometry-snap-flush'])], MONITORS)
        self.assertEqual(result, {'HDMI-A-1': True, 'eDP-1': False})

    def test_square_corners_leave_no_gap(self):
        self.assertFalse(corners.covered([client([FULL, 'geometry-snap-flush', 'geometry-snap-square'])], MONITORS)['HDMI-A-1'])

    def test_partial_cells_and_plain_windows_leave_none(self):
        for tags in ([HALF, 'geometry-snap-flush', 'geometry-snap-square'], [HALF, 'geometry-snap-flush'], [FULL], []):
            self.assertFalse(corners.covered([client(tags)], MONITORS)['HDMI-A-1'], tags)

    def test_windows_that_are_not_on_screen_do_not_count(self):
        tags = [FULL, 'geometry-snap-flush']
        for over in ({'mapped': False}, {'hidden': True}, {'workspace': {'name': '4'}}, {'floating': False}):
            self.assertFalse(corners.covered([client(tags, **over)], MONITORS)['HDMI-A-1'], over)

    def test_real_fullscreen_has_no_corners(self):
        self.assertFalse(corners.covered([client([FULL, 'geometry-snap-flush'], fullscreen=2)], MONITORS)['HDMI-A-1'])

    def test_special_workspace_in_front_counts(self):
        window = client([FULL, 'geometry-snap-flush'], monitor=0, workspace={'name': 'special:notes'})
        self.assertTrue(corners.covered([window], MONITORS)['eDP-1'])

    def test_starred_tags_from_hyprland_are_understood(self):
        self.assertTrue(corners.covered([client([FULL + '*', 'geometry-snap-flush*'])], MONITORS)['HDMI-A-1'])


class ParentTests(unittest.TestCase):
    def test_leaves_once_quickshell_is_gone(self):
        parents = iter([100, 100, 100, 1])
        out = io.StringIO()
        with mock.patch.object(corners.os, 'getppid', lambda: next(parents)), \
                mock.patch.object(corners, 'event_socket', side_effect=OSError), \
                mock.patch.object(corners, 'look', return_value={'HDMI-A-1': False}), \
                mock.patch.object(corners.time, 'sleep'), redirect_stdout(out):
            corners.main()
        self.assertEqual(out.getvalue().strip(), '{"HDMI-A-1": false}')


if __name__ == '__main__':
    unittest.main()
