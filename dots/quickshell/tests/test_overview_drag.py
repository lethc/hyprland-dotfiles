"""Exercise the production window tiles and drop targets without a compositor."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is not installed')
class OverviewDragTests(unittest.TestCase):
    def test_selection_and_workspace_drag(self):
        with tempfile.TemporaryDirectory(prefix='workspace-overview-test-') as directory:
            target = Path(directory)
            # Only palette/icon plumbing is stubbed; the interactive components
            # are copied straight from the application, never reimplemented.
            shutil.copytree(ROOT / 'tests' / 'overview_fixture', target, dirs_exist_ok=True)
            shutil.copy2(ROOT/'widgets/SurfaceEdge.qml',target/'widgets/SurfaceEdge.qml')
            (target / 'panels').mkdir()
            for name in ('OverviewWindowTile.qml', 'WorkspaceCard.qml', 'WindowTileMenu.qml', 'WorkspaceOverview.js'):
                shutil.copy2(ROOT / 'panels' / name, target / 'panels' / name)
            (target / 'panels' / 'qmldir').write_text('OverviewWindowTile 1.0 OverviewWindowTile.qml\nWorkspaceCard 1.0 WorkspaceCard.qml\nWindowTileMenu 1.0 WindowTileMenu.qml\n')
            result = subprocess.run([str(RUNNER), '-input', str(target / 'tst_drag.qml'), '-o', '-,txt'],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'},
                                    text=True, capture_output=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
