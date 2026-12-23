"""Which corners of the screen have a rounded window corner in them (scripts/screen-corners.py)."""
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
RIGHT = 'geometry-snap-cell-0.50000000000000000_0.00000000000000000_0.50000000000000000_1.00000000000000000'
TOP = 'geometry-snap-cell-0.00000000000000000_0.00000000000000000_1.00000000000000000_0.50000000000000000'
BOTTOM = 'geometry-snap-cell-0.00000000000000000_0.50000000000000000_1.00000000000000000_0.50000000000000000'
NONE, BOTH = {'left': False, 'right': False}, {'left': True, 'right': True}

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

    def test_the_corners_a_zone_reaches(self):
        for zone, expected in (([0, 0, 1, 1], {'left', 'right'}), ([0, .5, 1, .5], {'left', 'right'}), ([0, 0, 1, .5], set()),
                               ([0, 0, .5, 1], {'left'}), ([.5, .5, .5, .5], {'right'}), ([1/3, 0, 1/3, 1], set()),
                               ([2/3, 0, 1/3, 1], {'right'}), (None, set())):
            self.assertEqual(corners.foot_corners(zone), expected, zone)


class CoveredTests(unittest.TestCase):
    def test_rounded_full_window_covers_its_monitor_only(self):
        result = corners.covered([client([FULL, 'geometry-snap-flush'])], MONITORS)
        self.assertEqual(result, {'HDMI-A-1': BOTH, 'eDP-1': NONE})

    def test_square_corners_leave_no_gap(self):
        self.assertEqual(corners.covered([client([FULL, 'geometry-snap-flush', 'geometry-snap-square'])], MONITORS)['HDMI-A-1'], NONE)

    def test_partial_cells_count_only_in_the_corners_they_reach(self):
        shown = lambda *cells: corners.covered([client([cell, 'geometry-snap-flush']) for cell in cells], MONITORS)['HDMI-A-1']
        self.assertEqual(shown(HALF), {'left': True, 'right': False})
        self.assertEqual(shown(HALF, RIGHT), BOTH)
        self.assertEqual(shown(TOP), NONE)
        self.assertEqual(shown(TOP, BOTTOM), BOTH)

    def test_other_windows_leave_none(self):
        for tags in ([HALF, 'geometry-snap-flush', 'geometry-snap-square'], [FULL], []):
            self.assertEqual(corners.covered([client(tags)], MONITORS)['HDMI-A-1'], NONE, tags)

    def test_windows_that_are_not_on_screen_do_not_count(self):
        tags = [FULL, 'geometry-snap-flush']
        for over in ({'mapped': False}, {'hidden': True}, {'workspace': {'name': '4'}}, {'floating': False}):
            self.assertEqual(corners.covered([client(tags, **over)], MONITORS)['HDMI-A-1'], NONE, over)

    def test_real_fullscreen_has_no_corners(self):
        self.assertEqual(corners.covered([client([FULL, 'geometry-snap-flush'], fullscreen=2)], MONITORS)['HDMI-A-1'], NONE)

    def test_special_workspace_in_front_counts(self):
        window = client([FULL, 'geometry-snap-flush'], monitor=0, workspace={'name': 'special:notes'})
        self.assertEqual(corners.covered([window], MONITORS)['eDP-1'], BOTH)

    def test_starred_tags_from_hyprland_are_understood(self):
        self.assertEqual(corners.covered([client([FULL + '*', 'geometry-snap-flush*'])], MONITORS)['HDMI-A-1'], BOTH)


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
