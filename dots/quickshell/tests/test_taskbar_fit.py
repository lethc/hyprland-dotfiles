"""The bar's application list goes from names to icons as its room shrinks."""
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class TaskbarFitTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_fit(self):
        result = subprocess.run([str(RUNNER), '-input', str(ROOT / 'tests/qml/tst_taskbar_fit.qml')], text=True,
                                capture_output=True, timeout=30, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
