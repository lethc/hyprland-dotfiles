"""The room the countdown widget takes from the windows of the "beside" layout."""
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class WidgetSpaceTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_columns_and_messages(self):
        result = subprocess.run([RUNNER, '-input', ROOT / 'tests/qml/tst_widget_space.qml'], text=True, capture_output=True,
                                timeout=60, env=dict(os.environ, QT_QPA_PLATFORM='offscreen'))
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
