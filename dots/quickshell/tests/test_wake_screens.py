"""Coming back after hypridle forgot its on-resume: screens on and brightness restored, with fakes."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
UTILS = ROOT.parent / '.scripts/utils'
BUSCTL = '#!/bin/sh\nfor last; do :; done\necho "$last" > "$BACKLIGHT_ROOT/panel/brightness"\n'
HYPRCTL = '#!/bin/sh\nif [ "$1" = monitors ]; then cat "$FAKE/monitors"; else echo "$*" >> "$FAKE/dispatched"; fi\n'
DDCUTIL = '''#!/bin/sh
case "$3" in getvcp) echo "VCP 10 C $(cat "$FAKE/external") 100" ;; setvcp) echo "$5" > "$FAKE/external" ;; esac
'''


class WakeScreensTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.folder = Path(temporary.name)
        self.panel = self.folder / 'backlight/panel/brightness'
        card = self.folder / 'drm/card1-HDMI-A-1'
        for path in (self.panel.parent, card, self.folder / 'bin', self.folder / 'state'):
            path.mkdir(parents=True)
        (self.panel.parent / 'max_brightness').write_text('1000\n')
        self.panel.write_text('800\n')
        (self.folder / 'external').write_text('70\n')
        (card / 'status').write_text('connected\n')
        (card / 'ddc').symlink_to('../../i2c-3')
        for name, text in (('busctl', BUSCTL), ('hyprctl', HYPRCTL), ('ddcutil', DDCUTIL)):
            (self.folder / 'bin' / name).write_text(text)
            (self.folder / 'bin' / name).chmod(0o755)
        self.environment = {**os.environ, 'PATH': f"{self.folder / 'bin'}:{os.environ['PATH']}", 'FAKE': str(self.folder),
                            'BACKLIGHT_ROOT': str(self.folder / 'backlight'), 'DRM_ROOT': str(self.folder / 'drm'),
                            'XDG_RUNTIME_DIR': str(self.folder), 'XDG_STATE_HOME': str(self.folder / 'state'), 'PAUSE': '0', 'TRIES': '2'}
        self.screens(True, True)

    def screens(self, *on):
        (self.folder / 'monitors').write_text(json.dumps([{'dpmsStatus': status} for status in on], indent=4))

    def run_script(self, name, *arguments):
        subprocess.run([str(UTILS / name), *arguments], env=self.environment, capture_output=True, timeout=20)

    def levels(self):
        return int(self.panel.read_text()), int((self.folder / 'external').read_text())

    def dim(self):
        self.run_script('brightness', 'dim', 'idle', '10')
        self.run_script('externalBrightness', 'dim', '10')
        self.assertEqual(self.levels(), (100, 10))

    def test_everything_forgotten_comes_back(self):
        self.dim()
        self.screens(True, False)
        self.run_script('wakeScreens')
        self.assertEqual(self.levels(), (800, 70))
        self.assertIn('action = "on"', (self.folder / 'dispatched').read_text())

    def test_nothing_changes_when_hypridle_did_its_job(self):
        self.dim()
        self.run_script('brightness', 'restore', 'idle')
        self.run_script('externalBrightness', 'restore')
        self.panel.write_text('300\n')
        self.run_script('wakeScreens')
        self.assertEqual(self.levels(), (300, 70))
        self.assertFalse((self.folder / 'dispatched').exists())

    def test_the_low_battery_dimming_stays(self):
        self.run_script('brightness', 'dim', 'battery', '15')
        self.run_script('wakeScreens')
        self.assertEqual(self.levels()[0], 150)

    def test_it_is_watching_before_hypridle_acts(self):
        service = (ROOT / 'services/IdleRecovery.qml').read_text()
        own = int(re.search(r'timeout: (\d+)', service)[1])
        config = re.sub(r'#.*', '', (ROOT.parents[1] / 'hypridle.conf').read_text())
        self.assertLess(own, min(int(value) for value in re.findall(r'timeout\s*=\s*(\d+)', config)))
        self.assertIn('respectInhibitors: false', service)
        self.assertIn('IdleRecovery {', (ROOT / 'shell.qml').read_text())


if __name__ == '__main__':
    unittest.main()
