"""Runs every tests/qml/tst_*.qml that no other test file runs, so a new one is never left out."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
# Needs stand-ins for core/, which only loads inside Quickshell: see test_module_strip.
STUBBED = {'tst_module_strip'}


def run(path):
    return subprocess.run([str(RUNNER), '-input', str(path)], text=True, errors='replace', capture_output=True, timeout=60,
                          env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})


def loose():
    others = '\n'.join(path.read_text() for path in (ROOT / 'tests').glob('test_*.py') if path != Path(__file__).resolve())
    return [path for path in sorted((ROOT / 'tests/qml').glob('tst_*.qml'))
            if path.stem not in STUBBED and not re.search(rf'\b{path.stem}\b', others)]


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
class QmlFileTests(unittest.TestCase):
    def test_files_without_their_own_runner(self):
        files = loose()
        self.assertTrue(files)
        with ThreadPoolExecutor(3) as pool:
            for path, result in zip(files, pool.map(run, files)):
                with self.subTest(path.name):
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_module_strip(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'tests/qml'):
                (root / folder).mkdir(parents=True)
            (root / 'core/DesktopStyle.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool i3: false }\n')
            (root / 'core/qmldir').write_text('singleton DesktopStyle 1.0 DesktopStyle.qml\n')
            for name in ('widgets/HorizontalModuleStrip.qml', 'tests/qml/tst_module_strip.qml'):
                shutil.copyfile(ROOT / name, root / name)
            result = run(root / 'tests/qml/tst_module_strip.qml')
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
