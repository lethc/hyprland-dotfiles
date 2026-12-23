"""The brightness keys: steps of the panel through logind, with a fake backlight and busctl."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / '.scripts/utils/brightness'
BUSCTL = '#!/bin/sh\nfor last; do :; done\necho "$last" > "$BACKLIGHT_ROOT/panel/brightness"\n'
QUICKSHELL = '#!/bin/sh\necho "$@" >> "$BACKLIGHT_ROOT/../shown"\nexit ${QS_EXIT:-0}\n'


class BrightnessTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        self.panel = self.folder / 'backlight/panel'
        self.panel.mkdir(parents=True)
        (self.folder / 'bin').mkdir()
        for name, text in (('busctl', BUSCTL), ('quickshell', QUICKSHELL)):
            (self.folder / 'bin' / name).write_text(text)
            (self.folder / 'bin' / name).chmod(0o755)
        self.environment = {**os.environ, 'PATH': f"{self.folder / 'bin'}:{os.environ['PATH']}",
                            'BACKLIGHT_ROOT': str(self.folder / 'backlight'), 'XDG_RUNTIME_DIR': str(self.folder)}

    def start(self, direction, **extra):
        return subprocess.Popen([str(SCRIPT), direction], env={**self.environment, **extra}, stderr=subprocess.DEVNULL)

    def after(self, percent, direction, maximum=65535, **extra):
        (self.panel / 'max_brightness').write_text(f'{maximum}\n')
        (self.panel / 'brightness').write_text(f'{maximum * percent // 100}\n')
        self.assertEqual(self.start(direction, **extra).wait(10), 0)
        return round(int((self.panel / 'brightness').read_text()) * 100 / maximum)

    def test_steps_and_limits(self):
        for before, direction, expected in ((100, 'down', 90), (90, 'down', 80), (10, 'down', 5), (5, 'down', 5),
                                            (5, 'up', 10), (55, 'up', 60), (55, 'down', 50), (100, 'up', 100)):
            with self.subTest(before=before, direction=direction):
                self.assertEqual(self.after(before, direction), expected)
        self.assertEqual(self.after(50, 'up', maximum=255), 60)

    def test_the_bar_shows_it_and_is_not_needed(self):
        self.assertEqual(self.after(50, 'up'), 60)
        self.assertTrue((self.folder / 'shown').read_text().endswith('call brightness level 60\n'))
        self.assertEqual(self.after(50, 'up', QS_EXIT='255'), 60)

    def test_a_held_key_loses_no_step(self):
        self.after(100, 'up')
        for process in [self.start('down') for _ in range(5)]:
            self.assertEqual(process.wait(10), 0)
        self.assertEqual(round(int((self.panel / 'brightness').read_text()) * 100 / 65535), 50)

    def test_without_a_backlight_or_a_direction_nothing_changes(self):
        self.after(50, 'up')
        self.assertEqual(self.start('sideways').wait(10), 2)
        for file in self.panel.iterdir():
            file.unlink()
        self.panel.rmdir()
        self.assertEqual(self.start('up').wait(10), 1)


if __name__ == '__main__':
    unittest.main()
