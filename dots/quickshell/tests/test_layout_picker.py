import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('layout_picker', ROOT / 'scripts/workspace-layout-picker.py')
picker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(picker)


class LayoutPickerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / 'history.json'
        self.request = {'monitor': 'eDP-1', 'workspace': 'Extra', 'workspaceId': -12}

    def test_enter_alternates_between_the_two_last_layouts(self):
        current = 'auto'
        for chosen in ['master', 'auto', 'master', 'auto']:
            if self.path.exists():
                self.assertEqual(picker.ordered_modes(picker.read_history(self.path), current)[0], chosen)
            picker.save_history(self.path, self.request, chosen, current, 'dwindle')
            current = chosen
        self.assertEqual(len(set(picker.read_history(self.path)['recent'])), len(picker.backend.MODES))

    def test_current_is_last_and_unknown_or_corrupt_history_is_ignored(self):
        self.assertEqual(picker.ordered_modes({'recent': ['gone', 'master', 'master']}, 'dwindle'),
                         ['master', 'auto', 'beside', 'scrolling', 'monocle', 'dwindle'])
        self.path.write_text('invalid')
        self.assertEqual(picker.read_history(self.path), {})
        self.assertEqual(len(picker.ordered_modes({'recent': False}, 'auto')), 6)

    def test_empty_workspace_cache_is_scoped_to_session_and_monitor(self):
        picker.save_history(self.path, self.request, 'master', 'auto', 'dwindle')
        history = picker.read_history(self.path)
        observed = {'hasTiled': False, 'mode': 'auto', 'nativeMode': 'master'}
        with patch.object(picker.backend, 'status', return_value=observed):
            self.assertEqual(picker.current_mode(self.request, history)[0], 'master')
            self.assertEqual(picker.current_mode(self.request | {'monitor': 'HDMI-A-1'}, history)[0], 'auto')
            with patch.dict(os.environ, {'HYPRLAND_INSTANCE_SIGNATURE': 'another-session'}):
                self.assertEqual(picker.current_mode(self.request, history)[0], 'auto')

    def test_the_layout_beside_the_widget_is_read_from_hyprland(self):
        picker.save_history(self.path, self.request, 'beside', 'auto', 'dwindle')
        history = picker.read_history(self.path)
        for mode in ('auto', 'beside'):
            with patch.object(picker.backend, 'status', return_value={'hasTiled': False, 'mode': mode, 'nativeMode': 'dwindle'}):
                self.assertEqual(picker.current_mode(self.request, history)[0], mode)

    def test_cancel_does_not_dispatch_or_save(self):
        monitor = {'name': 'eDP-1', 'focused': True, 'activeWorkspace': {'name': 'Extra', 'id': -12}}
        with patch.object(picker, 'state_root', return_value=Path(self.temp.name)), \
             patch.object(picker.backend, 'query', return_value=[monitor]), \
             patch.object(picker, 'current_mode', return_value=('auto', 'dwindle')), \
             patch.object(picker.backend, 'has_widget', return_value=True), \
             patch.object(picker.menu, 'choose', return_value=None) as choose, \
             patch.object(picker.backend, 'apply') as apply, \
             patch.object(picker, 'save_history') as save:
            self.assertEqual(picker.main(), 0)
            self.assertEqual(choose.call_args.args[0][0], 'Flotante junto al widget')
            # Only offered on a monitor that shows the widget.
            with patch.object(picker.backend, 'has_widget', return_value=False):
                self.assertEqual(picker.main(), 0)
            self.assertEqual(choose.call_args.args[0][0], 'Dwindle')
            self.assertNotIn('Flotante junto al widget', choose.call_args.args[0])
            apply.assert_not_called()
            save.assert_not_called()

    def test_failed_or_stale_apply_never_saves_history(self):
        monitor = {'name': 'eDP-1', 'focused': True, 'activeWorkspace': {'name': 'Extra', 'id': -12}}
        with patch.object(picker, 'state_root', return_value=Path(self.temp.name)), \
             patch.object(picker.backend, 'query', return_value=[monitor]), \
             patch.object(picker, 'current_mode', return_value=('auto', 'dwindle')), \
             patch.object(picker.backend, 'has_widget', return_value=True), \
             patch.object(picker.menu, 'choose', return_value='0'), \
             patch.object(picker.backend, 'apply', side_effect=ValueError('Workspace changed')), \
             patch.object(picker, 'save_history') as save:
            with self.assertRaises(ValueError):
                picker.main()
            save.assert_not_called()


if __name__ == '__main__':
    unittest.main()
