"""How the TickTick desktop widgets stack up, and their wording."""
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path(os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'))


class DesktopWidgetTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_widget_helpers(self):
        result = subprocess.run([str(RUNNER), '-input', str(ROOT / 'tests/qml/tst_desktop_widgets.qml')],
                                env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
