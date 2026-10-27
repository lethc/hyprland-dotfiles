import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('sunset_control', Path(__file__).parents[1] / 'scripts/sunset-control.py')
sunset = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sunset)


class SunsetControlTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        for name, value in [('CACHE', self.base / 'cache'), ('STATE_FILE', self.base / 'preference')]:
            patcher = patch.object(sunset, name, value); patcher.start(); self.addCleanup(patcher.stop)
        self.saved_status = {'ok': True, 'gamma': 64, 'temperature': 7100}

    def invoke(self, action, percent=None, started=False, enabled=True):
        sunset.save_preference(enabled)
        with patch.object(sunset.shutil, 'which', return_value='/usr/bin/tool'), \
             patch.object(sunset, 'ensure_running', return_value=started), \
             patch.object(sunset, 'current', return_value=(7100, 64)), \
             patch.object(sunset, 'status', return_value=self.saved_status), \
             patch.object(sunset, 'ipc') as ipc:
            result = sunset.control(action, percent)
        self.assertEqual(result, self.saved_status)
        return ipc

    def test_absolute_brightness_preserves_current_temperature_and_filter_preference(self):
        for enabled in [True, False]:
            for percent in [10, 31, 100]:
                ipc = self.invoke('brightness', percent, enabled=enabled)
                ipc.assert_called_once_with('gamma', str(percent))
                self.assertEqual(sunset.preference(), enabled)

    def test_starting_daemon_restores_enabled_filter_before_setting_brightness(self):
        ipc = self.invoke('brightness', 72, started=True, enabled=True)
        self.assertEqual(ipc.call_args_list[0].args, ('temperature', '3500'))
        self.assertEqual(ipc.call_args_list[1].args, ('gamma', '72'))
        self.assertTrue(sunset.preference())

    def test_starting_with_filter_off_does_not_activate_it(self):
        ipc = self.invoke('brightness', 72, started=True, enabled=False)
        ipc.assert_called_once_with('gamma', '72')
        self.assertFalse(sunset.preference())

    def test_relative_bar_controls_use_the_same_gamma_without_changing_temperature(self):
        self.invoke('increase').assert_called_once_with('gamma', '74')
        self.invoke('decrease').assert_called_once_with('gamma', '54')

    def test_invalid_absolute_brightness_cannot_start_or_modify_the_daemon(self):
        with patch.object(sunset, 'ensure_running') as start, patch.object(sunset, 'ipc') as ipc:
            for percent in [None, 0, 9, 101, float('nan'), '80', True]:
                with self.assertRaises(ValueError): sunset.control('brightness', percent)
        start.assert_not_called(); ipc.assert_not_called()

    def test_status_never_starts_or_changes_daemon(self):
        with patch.object(sunset.shutil, 'which', return_value='/usr/bin/tool'), \
             patch.object(sunset, 'ensure_running') as start, \
             patch.object(sunset, 'current', return_value=(7100, 81)), \
             patch.object(sunset, 'ipc') as ipc:
            result = sunset.control('status')
        self.assertEqual(result['gamma'], 81); self.assertEqual(result['temperature'], 7100)
        start.assert_not_called(); ipc.assert_not_called()

    def test_reading_offline_state_is_unavailable_without_starting_daemon(self):
        with patch.object(sunset, 'current', side_effect=RuntimeError('offline')), \
             patch.object(sunset, 'ensure_running') as start:
            result = sunset.status()
        self.assertFalse(result['available']); self.assertIsNone(result['gamma']); start.assert_not_called()

    def test_failed_gamma_write_keeps_existing_filter_preference(self):
        sunset.save_preference(True)
        with patch.object(sunset.shutil, 'which', return_value='/usr/bin/tool'), \
             patch.object(sunset, 'ensure_running', return_value=False), \
             patch.object(sunset, 'current', return_value=(7100, 64)), \
             patch.object(sunset, 'ipc', side_effect=RuntimeError('write failed')):
            with self.assertRaises(RuntimeError): sunset.control('brightness', 35)
        self.assertTrue(sunset.preference())


if __name__ == '__main__':
    unittest.main()
