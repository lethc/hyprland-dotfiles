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

    def run_script(self, *arguments):
        return subprocess.run([str(SCRIPT), *arguments], env=self.environment, capture_output=True, timeout=10).returncode

    def level(self):
        return round(int((self.panel / 'brightness').read_text()) * 100 / 65535)

    def test_dimming_goes_back_to_the_exact_level_without_showing_it(self):
        self.after(70, 'up')
        (self.panel / 'brightness').write_text('43210\n')
        (self.folder / 'shown').unlink()
        for _ in range(2):  # a second one must not remember the dimmed level
            self.assertEqual(self.run_script('dim', 'idle', '10'), 0)
            self.assertEqual(self.level(), 10)
        self.assertEqual(self.run_script('restore', 'idle'), 0)
        self.assertEqual((self.panel / 'brightness').read_text(), '43210\n')
        self.assertFalse((self.folder / 'shown').exists())
        self.assertEqual([path.name for path in self.folder.glob('hypr-brightness.*')], ['hypr-brightness.lock'])

    def test_dimming_never_brightens_and_a_level_chosen_meanwhile_stays(self):
        self.after(10, 'down')
        self.run_script('dim', 'idle', '10')
        self.assertEqual(self.level(), 5)
        self.run_script('restore', 'idle')
        self.assertEqual(self.level(), 5)
        self.after(90, 'up')
        self.run_script('dim', 'battery', '15')
        self.start('up').wait(10)
        self.run_script('restore', 'battery')
        self.assertEqual(self.level(), 20)

    def test_idle_and_low_battery_together(self):
        for first, second in (('idle', 'battery'), ('battery', 'idle')):
            with self.subTest(first_restored=first):
                self.after(90, 'up')
                self.run_script('dim', 'battery', '15')
                self.run_script('dim', 'idle', '10')
                self.run_script('restore', first)
                self.assertEqual(self.level(), 15 if first == 'idle' else 10)
                self.run_script('restore', second)
                self.assertEqual(self.level(), 100)

    def test_a_wrong_request_changes_nothing(self):
        self.after(50, 'up')
        for arguments in (('dim',), ('dim', 'idle'), ('dim', '../x', '10'), ('dim', 'idle', 'x'), ('restore',)):
            self.assertEqual(self.run_script(*arguments), 2)
        self.assertEqual(self.run_script('restore', 'idle'), 0)
        self.assertEqual(self.level(), 60)

    def test_the_bar_reads_and_sets_a_level_without_showing_it(self):
        self.after(50, 'up')
        (self.folder / 'shown').unlink()
        answer = subprocess.run([str(SCRIPT), 'get'], env=self.environment, capture_output=True, text=True, timeout=10)
        self.assertEqual(answer.stdout, '60\n')
        for asked, expected in (('37', 37), ('0', 5), ('100', 100)):
            self.assertEqual(self.run_script('set', asked), 0)
            self.assertEqual(self.level(), expected)
        for wrong in (('set',), ('set', 'x')):
            self.assertEqual(self.run_script(*wrong), 2)
        self.assertEqual(self.level(), 100)
        self.assertFalse((self.folder / 'shown').exists())

    def test_without_a_backlight_or_a_direction_nothing_changes(self):
        self.after(50, 'up')
        self.assertEqual(self.start('sideways').wait(10), 2)
        for file in self.panel.iterdir():
            file.unlink()
        self.panel.rmdir()
        self.assertEqual(self.start('up').wait(10), 1)


if __name__ == '__main__':
    unittest.main()
