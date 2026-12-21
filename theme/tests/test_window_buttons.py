"""Hyprbar and GTK share one set of window-button colours; light themes get vivid ones."""
import importlib.util
import json
from pathlib import Path
import sys
import unittest

CORE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(CORE))
import adapters
from oklch import oklch

PALETTES = {path.stem: json.loads(path.read_text()) for path in (CORE / 'palettes').glob('*.json')}


def lightness(color):
    return oklch(*(channel / 255 for channel in adapters.rgb(color)))[0]


class WindowButtonTests(unittest.TestCase):
    def test_light_themes_get_lit_buttons_that_keep_their_hue(self):
        light = {name: p for name, p in PALETTES.items() if p['mode'] == 'light'}
        self.assertTrue(light)
        for name, profile in light.items():
            colors = adapters.window_buttons(profile['colors'], 'light', name)
            for action, role in (('close', 'red'), ('minimize', 'yellow'), ('maximize', 'green')):
                with self.subTest(theme=name, action=action):
                    self.assertGreater(lightness(colors[action]), 0.68)
                    before = oklch(*(channel / 255 for channel in adapters.rgb(profile['colors'][role])))[2]
                    after = oklch(*(channel / 255 for channel in adapters.rgb(colors[action])))[2]
                    self.assertLess(min(abs(before - after), 360 - abs(before - after)), 12)

    def test_dark_themes_keep_the_palette_colours(self):
        for name, profile in PALETTES.items():
            if profile['mode'] != 'dark':
                continue
            colors = adapters.window_buttons(profile['colors'], 'dark', name)
            for action, role in (('close', 'red'), ('minimize', 'yellow'), ('maximize', 'green')):
                with self.subTest(theme=name, action=action):
                    expected = profile['colors'][role]
                    if name == 'deepin-dark':
                        expected = adapters.blend(expected, '#000000', 0.12)
                    self.assertEqual(colors[action], expected)

    def test_gtk_uses_the_same_colours_and_light_ink_stays_dark(self):
        profile = PALETTES['rose-dawn']
        buttons = adapters.window_buttons(profile['colors'], 'light', 'rose-dawn')
        css = adapters._gtk_palette(profile['colors'], False, 'rose-dawn', 'light')
        for action, color in buttons.items():
            self.assertIn(f'@define-color rm_window_{action} {color};', css)
            self.assertIn(f'@define-color rm_window_{action}_ink {adapters.blend(color, "#000000", 0.78)};', css)
            self.assertLess(lightness(adapters.blend(color, '#000000', 0.78)), 0.35)

    def test_colors_lua_carries_the_buttons_for_hyprbar(self):
        spec = importlib.util.spec_from_file_location('theme_manager', CORE / 'theme-manager.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        profile = dict(PALETTES['rose-dawn'], id='rose-dawn')
        manager = module.Manager.__new__(module.Manager)
        manager.config = CORE
        lua = manager.outputs(profile)['colors.lua']
        buttons = adapters.window_buttons(profile['colors'], 'light', 'rose-dawn')
        for action, color in buttons.items():
            self.assertIn(f'  window{action.capitalize()} = "{color}",', lua)


    def test_zen_buttons_are_the_same_traffic_lights(self):
        profile = dict(PALETTES['rose-dawn'], id='rose-dawn')
        css = adapters.render(profile)['zen-userChrome.css']
        self.assertNotIn('{{', css)
        buttons = adapters.window_buttons(profile['colors'], 'light', 'rose-dawn')
        # Gecko wants each button's colours written out per rule (see the template), so
        # check every rule carries its own action's face, and the macOS mapping holds.
        for selector, action in (('titlebar-close', 'close'), ('titlebar-min', 'minimize'),
                                 ('titlebar-max', 'maximize'), ('titlebar-restore', 'maximize')):
            start = css.index(f'.{selector} > .toolbarbutton-icon {{')
            rule = css[start:css.index('}', start)]
            self.assertIn(f'background-color: {buttons[action]} !important', rule, selector)
            self.assertIn(adapters.blend(buttons[action], '#ffffff', 0.3), rule, selector)
        self.assertIn('width: 14px !important', css)
        self.assertIn('border-radius: 999px !important', css)
        self.assertGreater(len({buttons['close'], buttons['minimize'], buttons['maximize']}), 2)


if __name__ == '__main__':
    unittest.main()
