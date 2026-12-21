"""Settings moves the window buttons between the right edge (default) and the left."""
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

CORE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(CORE))
import adapters
import window_buttons_side as side

ROOT = CORE.parent


class SideTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.state = Path(self.temp.name) / 'hyprland.json'

    def test_default_is_right_and_bad_values_fall_back(self):
        self.assertEqual(side.side(self.state), 'right')
        for text in ('', 'not json', '[]', '{}', '{"windowButtonsSide": "up"}', '{"windowButtonsSide": 3}'):
            self.state.write_text(text)
            self.assertEqual(side.side(self.state), 'right', text)
        self.state.write_text('{"windowButtonsSide": "left"}')
        self.assertEqual(side.side(self.state), 'left')

    def test_layouts_put_the_colon_on_the_right_side(self):
        self.assertEqual(side.LAYOUTS['right'], ':minimize,maximize,close')
        self.assertEqual(side.LAYOUTS['left'], 'close,minimize,maximize:')

    def test_generated_gtk_settings_follow_the_choice(self):
        folder = Path(self.temp.name)
        for version in (3, 4):
            (folder / f'gtk{version}-settings.ini').write_text('[Settings]\ngtk-decoration-layout=old\ngtk-font-name=x\n')
        side.rewrite_settings('left', folder)
        for version in (3, 4):
            text = (folder / f'gtk{version}-settings.ini').read_text()
            self.assertIn('gtk-decoration-layout=close,minimize,maximize:\n', text)
            self.assertIn('gtk-font-name=x', text)
        side.rewrite_settings('right', folder)
        self.assertIn('gtk-decoration-layout=:minimize,maximize,close\n', (folder / 'gtk3-settings.ini').read_text())

    def test_apply_sets_gsettings_and_reloads_hyprland(self):
        self.state.write_text('{"windowButtonsSide": "left"}')
        calls = []
        env = {'XDG_CONFIG_HOME': self.temp.name, 'XDG_STATE_HOME': self.temp.name, 'HYPRLAND_INSTANCE_SIGNATURE': 'x'}
        (Path(self.temp.name) / 'quickshell/state').mkdir(parents=True)
        (Path(self.temp.name) / 'quickshell/state/hyprland.json').write_text('{"windowButtonsSide": "left"}')
        with patch.dict(os.environ, env), patch.object(side.shutil, 'which', lambda name: '/bin/' + name), \
                patch.object(side.subprocess, 'run', lambda command, **kw: calls.append(command)):
            side.apply()
        self.assertIn(['gsettings', 'set', 'org.gnome.desktop.wm.preferences', 'button-layout', 'close,minimize,maximize:'], calls)
        self.assertTrue(any(command[:2] == ['hyprctl', 'reload'] for command in calls))

    def test_gtk_templates_take_the_layout_from_the_choice(self):
        for version in (3, 4):
            self.assertIn('gtk-decoration-layout={{DECORATION_LAYOUT}}',
                          (CORE / f'templates/gtk{version}-settings.ini').read_text())
        for folder in ('gtk-4.0', 'gtk-4.0-red'):
            self.assertIn('gtk-decoration-layout=:minimize,maximize,close', (ROOT / f'dots/gtk/{folder}/settings.ini').read_text())

    def test_hyprbars_adds_the_buttons_nearest_the_edge_first(self):
        text = (ROOT / 'config/plugin/bar.lua').read_text()
        self.assertIn('bar_buttons_alignment = side', text)
        self.assertIn('{ "close", "minimize", "maximize" }', text)   # left: macOS
        self.assertIn('{ "close", "maximize", "minimize" }', text)   # right: minimize, maximize, close from the middle out
        self.assertIn('windowButtonsSide == "left"', (ROOT / 'config/user_settings.lua').read_text())


if __name__ == '__main__':
    unittest.main()
