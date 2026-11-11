"""Top bar defaults compared with the current preferences."""
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path(os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'))


class BarDefaultsReportTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_report(self):
        result = subprocess.run([str(RUNNER), '-input', str(ROOT / 'tests/qml/tst_bar_defaults_report.qml')],
                                env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
