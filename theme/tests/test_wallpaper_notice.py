"""Changing the wallpaper tells the palette manager at once, with a fake awww and home."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest

SCRIPTS = Path(__file__).resolve().parents[2] / 'dots/.scripts/utils/wallpaper'


class WallpaperNoticeTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)
        hypr = self.home / '.config/hypr'
        self.script = hypr / 'dots/.scripts/utils/wallpaper/wallpaper'
        shutil.copytree(SCRIPTS, self.script.parent)
        self.calls = self.home / 'calls'
        (hypr / 'theme').mkdir()
        (hypr / 'theme/theme-manager.py').write_text(
            f'import sys, time\ntime.sleep(.3)\nopen({str(self.calls)!r}, "a").write(" ".join(["manager", *sys.argv[1:]]) + "\\n")\n')
        self.binaries = self.home / 'bin'
        self.binaries.mkdir()

    def change(self, status=0):
        awww = self.binaries / 'awww'
        awww.write_text(f'#!/bin/sh\necho "awww $1" >> "{self.calls}"\n[ "$1" = query ] || exit {status}\n')
        awww.chmod(0o755)
        environment = {**os.environ, 'HOME': str(self.home), 'PATH': f'{self.binaries}:{os.environ["PATH"]}'}
        return subprocess.run([str(self.script)], env=environment, stdin=subprocess.DEVNULL,
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10).returncode

    def test_the_manager_looks_once_the_wallpaper_is_set_without_holding_the_picker(self):
        self.assertEqual(self.change(), 0)
        self.assertEqual(self.calls.read_text().splitlines(), ['awww query', 'awww img'])
        for _ in range(60):
            if 'manager' in self.calls.read_text():
                break
            time.sleep(.05)
        self.assertEqual(self.calls.read_text().splitlines()[2:], ['manager daemon --once'])

    def test_a_wallpaper_that_fails_is_reported_and_changes_no_palette(self):
        self.assertEqual(self.change(3), 3)
        time.sleep(.5)
        self.assertNotIn('manager', self.calls.read_text())


if __name__ == '__main__':
    unittest.main()
