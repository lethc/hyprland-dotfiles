"""Dimming the external monitors when idle, with fake connectors and a fake ddcutil."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / '.scripts/utils/externalBrightness'
# One file per bus holds "current maximum"; "asleep" makes it fail that many times.
DDCUTIL = '''#!/bin/bash
bus=$2; state=$FAKE/bus$bus
echo "$*" >> "$FAKE/calls"
[ -f "$state" ] || exit 1
left=$(cat "$FAKE/asleep" 2>/dev/null || echo 0)
if [ "$left" -gt 0 ]; then echo $((left - 1)) > "$FAKE/asleep"; exit 1; fi
read -r now max < "$state"
case "$3" in
  getvcp) echo "VCP 10 C $now $max" ;;
  setvcp) echo "$5 $max" > "$state" ;;
esac
'''


class ExternalBrightnessTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        for name in ('bin', 'drm', 'state'):
            (self.folder / name).mkdir()
        (self.folder / 'bin/ddcutil').write_text(DDCUTIL)
        (self.folder / 'bin/ddcutil').chmod(0o755)
        self.connector('eDP-1', 2)
        self.connector('HDMI-A-1', 3)
        self.set(2, 80)
        self.set(3, 70)
        self.environment = {**os.environ, 'PATH': f"{self.folder / 'bin'}:{os.environ['PATH']}", 'FAKE': str(self.folder), 'DRM_ROOT': str(self.folder / 'drm'),
                            'XDG_STATE_HOME': str(self.folder / 'state'), 'XDG_RUNTIME_DIR': str(self.folder), 'PAUSE': '0', 'TRIES': '5'}

    def connector(self, name, bus, status='connected'):
        card = self.folder / 'drm' / f'card1-{name}'
        card.mkdir(exist_ok=True)
        (card / 'status').write_text(status + '\n')
        if not (card / 'ddc').is_symlink():
            (card / 'ddc').symlink_to(f'../../i2c-{bus}')

    def set(self, bus, value, maximum=100):
        (self.folder / f'bus{bus}').write_text(f'{value} {maximum}\n')

    def level(self, bus):
        return int((self.folder / f'bus{bus}').read_text().split()[0])

    def run_script(self, *arguments):
        return subprocess.run([str(SCRIPT), *arguments], env=self.environment, capture_output=True, timeout=20).returncode

    def memory(self):
        return [path.name for path in (self.folder / 'state').rglob('*') if path.is_file()]

    def test_every_external_monitor_dims_and_goes_back(self):
        self.connector('DP-2', 7)
        self.set(7, 200, 250)
        for _ in range(2):  # a second one must not remember the dimmed level
            self.assertEqual(self.run_script('dim', '10'), 0)
            self.assertEqual([self.level(2), self.level(3), self.level(7)], [80, 10, 25])
        self.assertEqual(self.run_script('restore'), 0)
        self.assertEqual([self.level(2), self.level(3), self.level(7)], [80, 70, 200])
        self.assertEqual(self.memory(), [])

    def test_the_bar_reads_and_sets_one_monitor(self):
        self.connector('DP-2', 7)
        self.set(7, 200, 250)
        self.connector('DP-3', 8)  # does not take it
        self.connector('DP-4', 9, 'disconnected')
        answer = subprocess.run([str(SCRIPT), 'get'], env=self.environment, capture_output=True, text=True, timeout=20)
        self.assertEqual(sorted(answer.stdout.splitlines()), ['DP-2 80 250', 'HDMI-A-1 70 100'])
        self.assertEqual(self.run_script('set', 'DP-2', '40'), 0)
        self.assertEqual(self.run_script('set', 'HDMI-A-1', '55', '100'), 0)
        self.assertEqual([self.level(2), self.level(3), self.level(7)], [80, 55, 100])
        for missing in ('DP-3', 'DP-4', 'DP-9'):
            self.assertNotEqual(self.run_script('set', missing, '40'), 0)
        for wrong in (('set', 'DP-2'), ('set', 'DP-2', '101'), ('set', '../x', '10'), ('set', 'DP-2', '10', 'x')):
            self.assertEqual(self.run_script(*wrong), 2)
        self.assertEqual([self.level(3), self.level(7)], [55, 100])

    def test_never_brighter_and_a_level_chosen_meanwhile_stays(self):
        self.set(3, 5)
        self.run_script('dim', '10')
        self.run_script('restore')
        self.assertEqual(self.level(3), 5)
        self.set(3, 70)
        self.run_script('dim', '10')
        self.set(3, 40)
        self.run_script('restore')
        self.assertEqual(self.level(3), 40)
        self.assertEqual(self.memory(), [])

    def test_a_monitor_that_wakes_up_slowly_or_later(self):
        self.run_script('dim', '10')
        (self.folder / 'asleep').write_text('3')
        self.run_script('restore')
        self.assertEqual(self.level(3), 70)
        self.run_script('dim', '10')
        self.connector('HDMI-A-1', 3, 'disconnected')
        self.run_script('restore')
        self.assertEqual((self.level(3), self.memory()), (10, ['HDMI-A-1']))
        # Back again: the next idle spell still knows its earlier level.
        self.connector('HDMI-A-1', 3)
        self.run_script('dim', '10')
        self.run_script('restore')
        self.assertEqual((self.level(3), self.memory()), (70, []))

    def test_monitors_without_ddc_and_wrong_requests(self):
        (self.folder / 'bus3').unlink()
        self.assertEqual(self.run_script('dim', '10'), 0)
        self.assertEqual(self.run_script('restore'), 0)
        self.assertEqual(self.memory(), [])
        for arguments in ((), ('dim',), ('dim', 'x'), ('dim', '101'), ('up',)):
            self.assertEqual(self.run_script(*arguments), 2)


if __name__ == '__main__':
    unittest.main()
