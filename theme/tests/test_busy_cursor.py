"""The pointer shows its busy animation while a palette is being applied, and is always restored."""
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import busy_cursor


class Fixture(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.icons = self.root / 'icons'
        self.state = self.root / 'state'
        self.calls = []
        self.make_cursor('Bloom', ['left_ptr', 'text', 'progress', 'wait'])
        patchers = [patch.object(busy_cursor, 'icon_roots', return_value=[self.icons]),
                    patch.object(busy_cursor, 'icons_home', return_value=self.icons),
                    patch.object(busy_cursor, 'current_cursor', return_value=('Bloom', 24)),
                    patch.object(busy_cursor, 'set_cursor', side_effect=self.record)]
        for patcher in patchers:
            patcher.start()
            self.addCleanup(patcher.stop)

    def record(self, theme, size, run=None):
        self.calls.append((theme, size))
        return True

    def make_cursor(self, name, shapes, inherits=None):
        folder = self.icons / name / 'cursors'
        folder.mkdir(parents=True)
        for shape in shapes:
            (folder / shape).write_bytes(shape.encode())
        (self.icons / name / 'index.theme').write_text(
            '[Icon Theme]\nName=' + name + '\n' + (f'Inherits={inherits}\n' if inherits else ''))


class ThemeTests(Fixture):
    def test_every_shape_becomes_the_progress_animation(self):
        self.assertEqual(busy_cursor.build_theme('Bloom'), 'HyprBusy')
        shapes = self.icons / 'HyprBusy/cursors'
        for name in ('left_ptr', 'text', 'default', 'pointer', 'progress', 'wait', 'n-resize'):
            self.assertEqual((shapes / name).read_bytes(), b'progress', name)
        self.assertIn('Hidden=true', (self.icons / 'HyprBusy/index.theme').read_text())

    def test_the_theme_is_reused_until_the_cursor_changes(self):
        busy_cursor.build_theme('Bloom')
        inode = (self.icons / 'HyprBusy/index.theme').stat().st_ino
        busy_cursor.build_theme('Bloom')
        self.assertEqual((self.icons / 'HyprBusy/index.theme').stat().st_ino, inode)
        self.make_cursor('Other', ['left_ptr', 'wait'])
        busy_cursor.build_theme('Other')
        self.assertEqual((self.icons / 'HyprBusy/cursors/left_ptr').read_bytes(), b'wait')

    def test_wait_is_the_fallback_and_inherited_themes_are_followed(self):
        self.make_cursor('Parent', ['wait'])
        self.make_cursor('Child', ['left_ptr'], inherits='Parent')
        busy_cursor.build_theme('Child')
        self.assertEqual((self.icons / 'HyprBusy/cursors/left_ptr').read_bytes(), b'wait')

    def test_a_cursor_without_a_busy_shape_has_no_busy_theme(self):
        self.make_cursor('Plain', ['left_ptr'])
        self.assertIsNone(busy_cursor.build_theme('Plain'))
        self.assertIsNone(busy_cursor.build_theme('Missing'))
        self.assertFalse((self.icons / 'HyprBusy').exists())

    def test_a_folder_that_is_not_ours_is_never_replaced(self):
        mine = self.icons / 'HyprBusy'
        mine.mkdir()
        (mine / 'keep.txt').write_text('mine')
        self.assertIsNone(busy_cursor.build_theme('Bloom'))
        self.assertEqual((mine / 'keep.txt').read_text(), 'mine')


class CursorTests(Fixture):
    def test_the_busy_cursor_is_shown_and_the_real_one_restored(self):
        with busy_cursor.BusyCursor(self.state) as busy:
            busy.start()
            self.assertEqual(self.calls, [('HyprBusy', 24)])
            self.assertTrue((self.state / 'busy-cursor.json').is_file())
        self.assertEqual(self.calls, [('HyprBusy', 24), ('Bloom', 24)])
        self.assertFalse((self.state / 'busy-cursor.json').exists())

    def test_starting_twice_changes_nothing_more(self):
        busy = busy_cursor.BusyCursor(self.state)
        busy.start()
        busy.start()
        busy.stop()
        busy.stop()
        self.assertEqual(self.calls, [('HyprBusy', 24), ('Bloom', 24)])

    def test_an_error_still_restores_the_cursor(self):
        with self.assertRaises(RuntimeError), busy_cursor.BusyCursor(self.state) as busy:
            busy.start()
            raise RuntimeError('boom')
        self.assertEqual(self.calls[-1], ('Bloom', 24))

    def test_disabled_or_unavailable_does_nothing(self):
        busy_cursor.BusyCursor(self.state, enabled=False).start()
        with patch.object(busy_cursor, 'current_cursor', return_value=(None, None)):
            busy_cursor.BusyCursor(self.state).start()
        self.make_cursor('Plain', ['left_ptr'])
        with patch.object(busy_cursor, 'current_cursor', return_value=('Plain', 24)):
            busy_cursor.BusyCursor(self.state).start()
        self.assertEqual(self.calls, [])

    def test_a_failed_switch_leaves_no_marker(self):
        with patch.object(busy_cursor, 'set_cursor', return_value=False):
            busy = busy_cursor.BusyCursor(self.state)
            busy.start()
        self.assertFalse(busy.active)
        self.assertFalse((self.state / 'busy-cursor.json').exists())

    def test_a_manager_that_died_does_not_leave_the_busy_cursor_behind(self):
        self.state.mkdir()
        (self.state / 'busy-cursor.json').write_text(json.dumps({'pid': 2 ** 22 + 12345, 'theme': 'Bloom', 'size': 28}))
        with patch.object(busy_cursor, '_alive', return_value=False):
            busy_cursor.BusyCursor(self.state).recover()
        self.assertEqual(self.calls, [('Bloom', 28)])
        self.assertFalse((self.state / 'busy-cursor.json').exists())

    def test_the_cursor_of_a_running_manager_is_left_alone(self):
        self.state.mkdir()
        (self.state / 'busy-cursor.json').write_text(json.dumps({'pid': os.getpid() + 1, 'theme': 'Bloom', 'size': 24}))
        with patch.object(busy_cursor, '_alive', return_value=True):
            busy_cursor.BusyCursor(self.state).recover()
        self.assertEqual(self.calls, [])
        self.assertTrue((self.state / 'busy-cursor.json').exists())


    def test_a_busy_theme_in_the_settings_is_never_taken_for_the_real_cursor(self):
        with patch.object(busy_cursor, 'current_cursor', return_value=('HyprBusy', 24)), \
                patch.object(busy_cursor, 'real_cursor', return_value='Bloom'):
            cursor = busy_cursor.BusyCursor(self.state)
            cursor.start()
            cursor.stop()
        self.assertEqual(self.calls, [('HyprBusy', 24), ('Bloom', 24)])

    def test_without_a_known_real_cursor_nothing_is_switched(self):
        with patch.object(busy_cursor, 'current_cursor', return_value=('HyprBusy', 24)), \
                patch.object(busy_cursor, 'real_cursor', return_value=None):
            busy_cursor.BusyCursor(self.state).start()
        self.assertEqual(self.calls, [])

    def test_a_second_manager_does_not_take_over_a_running_one(self):
        self.state.mkdir()
        (self.state / 'busy-cursor.json').write_text(json.dumps({'pid': os.getpid() + 1, 'theme': 'Bloom', 'size': 24}))
        with patch.object(busy_cursor, '_alive', return_value=True):
            busy_cursor.BusyCursor(self.state).start()
        self.assertEqual(self.calls, [])
        self.assertEqual(json.loads((self.state / 'busy-cursor.json').read_text())['theme'], 'Bloom')

    def test_real_cursor_skips_the_busy_theme(self):
        home = self.root / 'home'
        (home / '.icons/default').mkdir(parents=True)
        (home / '.icons/default/index.theme').write_text('[Icon Theme]\nInherits=Bloom\n')
        with patch.dict(os.environ, {'XCURSOR_THEME': 'HyprBusy'}), patch.object(busy_cursor.Path, 'home', return_value=home):
            self.assertEqual(busy_cursor.real_cursor(), 'Bloom')


class HyprctlTests(unittest.TestCase):
    def test_hyprctl_gets_the_instance_signature_when_the_service_lacks_it(self):
        with tempfile.TemporaryDirectory() as directory:
            runtime = Path(directory)
            (runtime / 'hypr/abc123').mkdir(parents=True)
            (runtime / 'hypr/abc123/.socket.sock').write_text('')
            with patch.dict(os.environ, {'XDG_RUNTIME_DIR': str(runtime)}), \
                    patch.dict(os.environ, {'HYPRLAND_INSTANCE_SIGNATURE': ''}):
                env = busy_cursor.hyprland_environment()
            self.assertEqual(env['HYPRLAND_INSTANCE_SIGNATURE'], 'abc123')

    def test_without_a_running_hyprland_the_cursor_is_not_touched(self):
        with tempfile.TemporaryDirectory() as directory, \
                patch.dict(os.environ, {'XDG_RUNTIME_DIR': directory, 'HYPRLAND_INSTANCE_SIGNATURE': ''}):
            self.assertIsNone(busy_cursor.hyprland_environment())
            self.assertFalse(busy_cursor.set_cursor('Bloom', 24))


if __name__ == '__main__':
    unittest.main()
