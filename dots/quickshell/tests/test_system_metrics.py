import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch
import shutil

spec = importlib.util.spec_from_file_location('system_metrics', Path(__file__).parents[1] / 'scripts/system-metrics.py')
metrics = importlib.util.module_from_spec(spec)
spec.loader.exec_module(metrics)


class SystemMetricsTests(unittest.TestCase):
    def test_guest_time_is_not_counted_twice(self):
        self.assertEqual(metrics.cpu_sample('cpu 10 20 30 40 50 60 70 80 100 200\ncpu0 0'), (360, 90))

    def test_busy_percentage_uses_interval_not_uptime_average(self):
        self.assertEqual(metrics.cpu_percent((1000, 700), (1100, 725)), 75)

    def test_first_missing_or_reset_sample_does_not_claim_zero_usage(self):
        for previous, current in [(None, (10, 5)), ((10, 5), None), ((10, 5), (10, 5)), ((20, 10), (10, 5)), ((10, 5), (20, 4))]:
            self.assertIsNone(metrics.cpu_percent(previous, current))

    def test_idle_and_fully_busy_intervals(self):
        self.assertEqual(metrics.cpu_percent((10, 5), (20, 15)), 0)
        self.assertEqual(metrics.cpu_percent((10, 5), (20, 5)), 100)

    def test_invalid_idle_delta_is_unavailable(self):
        self.assertIsNone(metrics.cpu_percent((10, 5), (20, 16)))

    def test_disk_reports_usage_and_available_bytes_for_requested_filesystem(self):
        disk = shutil._ntuple_diskusage(1000, 400, 600)
        with patch.object(metrics.shutil, 'disk_usage', return_value=disk) as probe:
            self.assertEqual(metrics.read_disk('/home/example'), dict(path='/home/example', total=1000, used=400, free=600, percentage=40))
            probe.assert_called_once_with('/home/example')

    def test_unavailable_disk_does_not_claim_free_space(self):
        with patch.object(metrics.shutil, 'disk_usage', side_effect=OSError):
            self.assertIsNone(metrics.read_disk('/unavailable'))

    def test_short_legacy_proc_stat_is_supported(self):
        self.assertEqual(metrics.cpu_sample('cpu 1 2 3 4'), (10, 4))


if __name__ == '__main__':
    unittest.main()
