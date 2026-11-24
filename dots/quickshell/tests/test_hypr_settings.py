"""Hyprland options from the Settings window: schema, Lua reader, live reader."""
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
HYPR = ROOT.parents[1]
SCHEMA = json.loads((ROOT / 'config/hypr-options.json').read_text())
LUA = shutil.which('lua5.4') or shutil.which('lua')
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class SchemaTests(unittest.TestCase):
    def test_every_option_is_well_formed(self):
        keys = set()
        for option in SCHEMA['options']:
            key = option['key']
            self.assertNotIn(key, keys)
            keys.add(key)
            # Lua table keys: no dashes (Hyprland names tap-to-click tap_to_click).
            self.assertRegex(key, r'^[a-z_]+(\.[a-z_]+)+$')
            self.assertIn(option['type'], {'bool', 'int', 'float', 'choice'})
            self.assertEqual(len(option['label']), 2)
            if option['type'] in {'int', 'float'}:
                self.assertLessEqual(option['min'], option['default'])
                self.assertLessEqual(option['default'], option['max'])
            if option['type'] == 'choice':
                self.assertIn(option['default'], [c['value'] for c in option['options']])

    def test_pages_only_use_schema_keys(self):
        source = (ROOT / 'panels/DesktopPersonalization.qml').read_text() + (ROOT / 'panels/settings/GesturesPage.qml').read_text()
        used = set(re.findall(r'"((?:general|decoration|animations|scrolling|misc|input|cursor|gestures)\.[a-z_.]+)"', source))
        known = {o['key'] for o in SCHEMA['options']}
        self.assertTrue(used)
        self.assertEqual(used - known, set())
        self.assertEqual(known - used, set(), 'every option should appear on a page')


@unittest.skipUnless(LUA, 'lua unavailable')
class LuaReaderTests(unittest.TestCase):
    def run_lua(self, state, script):
        with tempfile.TemporaryDirectory() as home:
            quickshell = Path(home) / 'quickshell'
            (quickshell / 'config').mkdir(parents=True)
            (quickshell / 'state').mkdir()
            shutil.copyfile(ROOT / 'config/hypr-options.json', quickshell / 'config/hypr-options.json')
            if state is not None:
                (quickshell / 'state/hyprland.json').write_text(state)
            prelude = ('package.path = %r .. "/?.lua;" .. package.path\n'
                       'applied = {}\nhl = {config = function(t) applied[#applied + 1] = t end}\n'
                       'local u = require("user_settings")\n') % str(HYPR / 'config')
            result = subprocess.run([LUA, '-e', prelude + script], capture_output=True, text=True,
                                    env={**os.environ, 'XDG_CONFIG_HOME': home}, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr)
            return result.stdout.strip()

    def test_applies_only_valid_known_options(self):
        state = json.dumps({'options': {'decoration.rounding': 4, 'decoration.blur.enabled': False,
                                        'general.layout': 'bogus', 'general.gaps_in': 99, 'evil.key': 1,
                                        'input.touchpad.tap_to_click': False, 'decoration.active_opacity': 0.8}})
        out = self.run_lua(state, 'u.apply()\nlocal t = applied[1]\n'
                           'print(#applied, t.decoration.rounding, t.decoration.blur.enabled, t.general, '
                           't.input.touchpad.tap_to_click, t.decoration.active_opacity, t.evil)')
        self.assertEqual(out.split('\t'), ['1', '4', 'false', 'nil', 'false', '0.8', 'nil'])

    def test_default_workspace_layout(self):
        out = self.run_lua(json.dumps({'workspaceLayout': 'dwindle'}),
                           'u.apply()\nprint(u.default_layout(), applied[1].general.layout)')
        self.assertEqual(out.split('\t'), ['dwindle', 'dwindle'])
        out = self.run_lua(json.dumps({'workspaceLayout': 'rm -rf'}), 'u.apply()\nprint(u.default_layout(), #applied)')
        self.assertEqual(out.split('\t'), ['auto', '0'])
        # The i3 desktop style tiles where others float.
        i3 = 'package.loaded["config.desktop_style"] = {i3 = true}\n'
        out = self.run_lua(json.dumps({'workspaceLayout': 'auto'}), i3 + 'u.apply()\nprint(u.default_layout(), applied[1].general.layout)')
        self.assertEqual(out.split('\t'), ['dwindle', 'dwindle'])
        out = self.run_lua(json.dumps({'workspaceLayout': 'master'}), i3 + 'print(u.default_layout())')
        self.assertEqual(out, 'master')

    def test_missing_or_broken_state_applies_nothing(self):
        self.assertEqual(self.run_lua(None, 'u.apply()\nprint(#applied)'), '0')
        self.assertEqual(self.run_lua('{"options": {', 'u.apply()\nprint(#applied)'), '0')

    def test_monitor_overrides_merge_and_validate(self):
        state = json.dumps({'monitors': {'HDMI-A-1': {'mode': '1920x1080@100.00', 'scale': 1.25, 'transform': 1},
                                         'eDP-1': {'mode': 'rm -rf', 'scale': 9, 'transform': 2.5}}})
        out = self.run_lua(state, 'local a = u.monitor({output = "HDMI-A-1", mode = "preferred", position = "0x0", scale = 1})\n'
                           'local b = u.monitor({output = "eDP-1", mode = "preferred", scale = 1})\n'
                           'print(a.mode, a.scale, a.transform, a.position, b.mode, b.scale, b.transform)')
        self.assertEqual(out.split('\t'), ['1920x1080@100.00', '1.25', '1', '0x0', 'preferred', '1', 'nil'])

    def test_decoder_handles_escapes_and_rejects_trailing_data(self):
        out = self.run_lua(None, 'local d = u.decode([[{"a": ["x\\"y\\u00e9", -1.5e2, true], "b": {}}]])\n'
                           'print(d.a[1], d.a[2], d.a[3], next(d.b))\nprint(pcall(u.decode, "{} x"))')
        self.assertEqual(out.splitlines()[0].split('\t'), ['x"yé', '-150.0', 'true', 'nil'])
        self.assertTrue(out.splitlines()[1].startswith('false'))


class LiveReaderTests(unittest.TestCase):
    def test_converts_getoption_replies(self):
        spec = importlib.util.spec_from_file_location('hypr_settings', ROOT / 'scripts/hypr_settings.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        option = {o['key']: o for o in SCHEMA['options']}
        convert = module.convert
        self.assertEqual(convert(option['general.gaps_out'], {'css': '5 5 5 5'}), 5)
        self.assertIs(convert(option['decoration.blur.enabled'], {'int': 0}), False)
        self.assertEqual(convert(option['decoration.active_opacity'], {'float': 0.849999}), 0.85)
        self.assertEqual(convert(option['input.accel_profile'], {'str': '[[EMPTY]]'}), 'adaptive')
        self.assertEqual(convert(option['input.follow_mouse'], {'int': 1}), 1)
        self.assertIsNone(convert(option['input.accel_profile'], {}))


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
class LogicTests(unittest.TestCase):
    def test_qml_logic(self):
        result = subprocess.run([str(RUNNER), '-input', str(ROOT / 'tests/qml/tst_hypr_settings.qml')],
                                env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
