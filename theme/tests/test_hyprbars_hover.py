"""The hyprbars patches (per-button hover, glossy buttons) are opt-in: stock plugin by default."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'ensure-hyprbars-hover.py'
spec = importlib.util.spec_from_file_location('ensure_hyprbars_hover', SCRIPT)
ensure = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ensure)


class Fixture(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.state = self.root / 'hyprland.json'
        self.calls = []
        self.plugins = []
        env = patch.dict(os.environ, {'XDG_CACHE_HOME': str(self.root / 'cache'), 'XDG_CONFIG_HOME': str(self.root)})
        env.start()
        self.addCleanup(env.stop)
        runner = patch.object(ensure, 'run', side_effect=self.fake_run)
        runner.start()
        self.addCleanup(runner.stop)

    def fake_run(self, *args):
        self.calls.append(args)
        if args[:3] == ('hyprctl', '-j', 'plugin'):
            return json.dumps(self.plugins)
        return 'ok'

    def load(self, version, patched_path=None):
        self.plugins = [{'name': 'hyprbars', 'version': version}]
        if patched_path:
            marker = self.root / 'cache/hyprbars-hover/loaded-path'
            marker.parent.mkdir(parents=True)
            marker.write_text(patched_path)


class WantedTests(Fixture):
    def test_off_unless_explicitly_enabled(self):
        self.assertEqual(ensure.wanted(self.state), [])
        for text in ('', 'not json', '[]', '{}', '{"hyprbarsIndividualHover": "yes"}', '{"hyprbarsGlossyButtons": false}'):
            self.state.write_text(text)
            self.assertEqual(ensure.wanted(self.state), [], text)

    def test_each_saved_choice_selects_its_patch(self):
        self.state.write_text('{"hyprbarsIndividualHover": true}')
        self.assertEqual(ensure.wanted(self.state), ['hover'])
        self.state.write_text('{"hyprbarsGlossyButtons": true}')
        self.assertEqual(ensure.wanted(self.state), ['glossy'])
        self.state.write_text('{"hyprbarsGlossyButtons": true, "hyprbarsIndividualHover": true}')
        self.assertEqual(ensure.wanted(self.state), ['hover', 'glossy'])

    def test_the_loaded_version_names_the_patches(self):
        self.assertEqual(ensure.version_for(['glossy']), '1.0-glossy')
        self.assertEqual(ensure.version_for(['hover', 'glossy']), '1.0-hover+glossy')
        self.assertTrue(ensure.is_patched('1.0-hover+glossy'))
        self.assertFalse(ensure.is_patched('1.0'))

    def test_every_patch_file_exists(self):
        for _, patch_file in ensure.FEATURES.values():
            self.assertTrue((SCRIPT.parent/'hyprbars-hover'/patch_file).is_file(), patch_file)

    def test_the_patches_apply_to_the_bundled_source(self):
        if not shutil.which('patch'):
            self.skipTest('patch is unavailable')
        folder = SCRIPT.parent / 'hyprbars-hover'
        with tempfile.TemporaryDirectory() as temporary:
            with tarfile.open(folder / 'source.tar.xz') as package:
                package.extractall(temporary, filter='data')
            for _, patch_file in ensure.FEATURES.values():
                subprocess.run(['patch', '-d', temporary, '-p1', '-i', str(folder / patch_file)], check=True, capture_output=True)

    def test_glossy_buttons_leave_a_light_bar_without_shadow(self):
        text = (SCRIPT.parent / 'hyprbars-hover' / 'glossy.patch').read_text()
        self.assertIn('if (shadowed)', text)
        self.assertIn('< 0.5', text)  # luma of the bar colour decides

    def test_state_lives_next_to_the_other_quickshell_settings(self):
        self.assertEqual(ensure.state_path(), self.root / 'quickshell/state/hyprland.json')


class SwitchTests(Fixture):
    def test_default_leaves_the_stock_plugin_alone(self):
        self.load('1.0')
        ensure.main()
        self.assertEqual([c[:3] for c in self.calls], [('hyprctl', '-j', 'plugin')])

    def test_disabling_restores_the_hyprpm_plugin(self):
        self.load('1.0-hover', '/cache/patched.so')
        ensure.main()
        commands = [c for c in self.calls if c[:2] == ('hyprctl', 'plugin')]
        self.assertEqual(commands[0], ('hyprctl', 'plugin', 'unload', '/cache/patched.so'))
        self.assertEqual(commands[1], ('hyprctl', 'plugin', 'load', str(ensure.stock_library())))
        self.assertEqual(self.calls[-1], ('hyprctl', 'reload'))
        self.assertFalse((self.root / 'cache/hyprbars-hover/loaded-path').exists())

    def test_failed_restore_puts_the_patched_plugin_back(self):
        self.load('1.0-hover', '/cache/patched.so')
        real = self.fake_run

        def refuse_stock(*args):
            if args[:3] == ('hyprctl', 'plugin', 'load') and args[3] == str(ensure.stock_library()):
                self.calls.append(args)
                return 'error'
            return real(*args)
        with patch.object(ensure, 'run', side_effect=refuse_stock):
            with self.assertRaises(RuntimeError):
                ensure.main()
        self.assertEqual(self.calls[-1], ('hyprctl', 'plugin', 'load', '/cache/patched.so'))


class PatchTests(unittest.TestCase):
    def test_every_combination_applies_to_the_shipped_source(self):
        import itertools, shutil, subprocess, tarfile
        if not shutil.which('patch'):
            self.skipTest('patch unavailable')
        source = SCRIPT.parent/'hyprbars-hover'
        names = list(ensure.FEATURES)
        for size in (1, 2):
            for combo in itertools.combinations(names, size):
                with tempfile.TemporaryDirectory() as stage:
                    with tarfile.open(source/'source.tar.xz') as package:
                        package.extractall(stage, filter='data')
                    for name in combo:
                        subprocess.run(['patch', '-d', stage, '-p1', '-i', str(source/ensure.FEATURES[name][1])],
                                       check=True, capture_output=True)
                    self.assertIn('"Vaxry", "1.0"}', (Path(stage)/'hyprbars/main.cpp').read_text())


if __name__ == '__main__':
    unittest.main()
