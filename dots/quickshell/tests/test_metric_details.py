import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import patch
import shutil

SCRIPT = Path(__file__).parents[1] / 'scripts/metric-details.py'
spec = importlib.util.spec_from_file_location('metric_details', SCRIPT)
details = importlib.util.module_from_spec(spec)
spec.loader.exec_module(details)


class MetricDetailsTests(unittest.TestCase):
    def test_meminfo_converts_kibibytes_to_bytes(self):
        values = details.meminfo('MemTotal:       16000 kB\nMemAvailable:    4000 kB\nHugePages_Total:       0\n')
        self.assertEqual(values['MemTotal'], 16000 * 1024)
        self.assertEqual(values['MemAvailable'], 4000 * 1024)
        self.assertEqual(values['HugePages_Total'], 0)

    def test_cpu_counters_split_aggregate_and_threads_without_other_lines(self):
        text = 'cpu 10 0 10 70 10 0 0 0\ncpu0 5 0 5 35 5\ncpu1 5 0 5 35 5\nintr 99\nctxt 5'
        self.assertEqual(details.cpu_counters(text), [(100, 80), (50, 40), (50, 40)])

    def test_busy_percentage_and_invalid_intervals(self):
        self.assertEqual(details.busy((100, 80), (200, 130)), 50.0)
        for current in [(100, 80), (90, 70), (200, 190)]:
            self.assertIsNone(details.busy((100, 80), current))

    def test_mounts_keep_real_filesystems_once_per_device(self):
        text = '\n'.join([
            'proc /proc proc rw 0 0',
            '/dev/sda2 / btrfs rw 0 0',
            '/dev/sda2 /home btrfs rw 0 0',
            'tmpfs /run tmpfs rw 0 0',
            '/dev/sda1 /boot/efi vfat rw 0 0',
            '/dev/sdb1 /mnt/with\\040space ext4 rw 0 0'])
        self.assertEqual(details.mounts(text), [
            ('/dev/sda2', '/', 'btrfs'), ('/dev/sda1', '/boot/efi', 'vfat'), ('/dev/sdb1', '/mnt/with space', 'ext4')])

    def test_disk_reports_free_bytes_and_orders_system_then_home_then_rest(self):
        home = str(Path.home())
        usage = {'/': shutil._ntuple_diskusage(1000, 400, 600), home: shutil._ntuple_diskusage(500, 100, 400),
                 '/boot': shutil._ntuple_diskusage(10, 1, 9)}
        mounted = [('/dev/c', '/boot', 'vfat'), ('/dev/b', home, 'ext4'), ('/dev/a', '/', 'ext4')]
        with patch.object(details, 'mounts', return_value=mounted), \
                patch.object(details.shutil, 'disk_usage', side_effect=lambda path: usage[path]):
            result = details.disk()
        self.assertEqual([v['mount'] for v in result['volumes']], ['/', home, '/boot'])
        root = result['volumes'][0]
        self.assertEqual((root['total'], root['used'], root['free'], root['percentage']), (1000, 400, 600, 40))
        self.assertTrue(root['system'])
        self.assertTrue(result['volumes'][1]['home'])

    def test_unreadable_or_empty_volumes_are_skipped(self):
        def probe(path):
            if path == '/gone':
                raise OSError
            return shutil._ntuple_diskusage(0, 0, 0) if path == '/empty' else shutil._ntuple_diskusage(10, 5, 5)
        with patch.object(details, 'mounts', return_value=[('/dev/a', '/gone', 'ext4'), ('/dev/b', '/empty', 'ext4'), ('/dev/c', '/', 'ext4')]), \
                patch.object(details.shutil, 'disk_usage', side_effect=probe):
            self.assertEqual([v['mount'] for v in details.disk()['volumes']], ['/'])

    def test_ram_uses_available_memory_for_used_and_ranks_by_resident_size(self):
        meminfo = ('MemTotal: 1000 kB\nMemFree: 100 kB\nMemAvailable: 400 kB\nBuffers: 50 kB\nCached: 200 kB\n'
                   'SReclaimable: 20 kB\nShmem: 30 kB\nSwapTotal: 500 kB\nSwapFree: 450 kB\n')
        with patch.object(details, 'read', side_effect=lambda path: meminfo if str(path) == '/proc/meminfo' else ''):
            result = details.ram()
        self.assertEqual((result['total'], result['used'], result['available']), (1000 * 1024, 600 * 1024, 400 * 1024))
        self.assertEqual((result['free'], result['cached'], result['buffers'], result['shared']),
                         (100 * 1024, 220 * 1024, 50 * 1024, 30 * 1024))
        self.assertEqual((result['swapTotal'], result['swapUsed']), (500 * 1024, 50 * 1024))
        self.assertLessEqual(len(result['processes']), details.TOP)
        sizes = [p['bytes'] for p in result['processes']]
        self.assertEqual(sizes, sorted(sizes, reverse=True))

    def test_each_kind_prints_one_json_object_and_unknown_kinds_fail(self):
        for kind in ('cpu', 'ram', 'disk', 'network'):
            done = subprocess.run([sys.executable, '-I', str(SCRIPT), kind], capture_output=True, text=True, timeout=20)
            self.assertEqual(done.returncode, 0, kind)
            self.assertIsInstance(json.loads(done.stdout), dict)
        done = subprocess.run([sys.executable, '-I', str(SCRIPT), 'bogus'], capture_output=True, text=True, timeout=20)
        self.assertEqual(done.returncode, 2)
        self.assertIn('error', json.loads(done.stdout))

    def test_cpu_ranking_excludes_the_probe_itself(self):
        done = subprocess.run([sys.executable, '-I', str(SCRIPT), 'cpu'], capture_output=True, text=True, timeout=20)
        result = json.loads(done.stdout)
        self.assertEqual(len(result['cores']), result['threads'])
        self.assertLessEqual(len(result['processes']), details.TOP)


if __name__ == '__main__':
    unittest.main()
