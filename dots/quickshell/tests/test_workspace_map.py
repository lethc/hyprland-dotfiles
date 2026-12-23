"""The plan of a workspace in the Skyline bar, the single name beside it and the clock's two pieces."""
import os
from pathlib import Path
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class WorkspaceMapTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_plan(self):
        result = subprocess.run([str(RUNNER), '-input', str(ROOT / 'tests/qml/tst_workspace_map.qml')], text=True, capture_output=True,
                                timeout=30, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
