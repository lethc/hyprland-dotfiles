"""The per-button hyprbars hover is opt-in: stock plugin by default, patched copy only when saved."""
import importlib.util
import json
import os
from pathlib import Path
import sys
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
        self.assertFalse(ensure.wanted(self.state))
        for text in ('', 'not json', '[]', '{}', '{"hyprbarsIndividualHover": "yes"}', '{"hyprbarsIndividualHover": false}'):
            self.state.write_text(text)
            self.assertFalse(ensure.wanted(self.state), text)
        self.state.write_text('{"hyprbarsIndividualHover": true}')
        self.assertTrue(ensure.wanted(self.state))

    def test_state_lives_next_to_the_other_quickshell_settings(self):
        self.assertEqual(ensure.state_path(), self.root / 'quickshell/state/hyprland.json')


class SwitchTests(Fixture):
    def test_default_leaves_the_stock_plugin_alone(self):
        self.load('1.0')
        ensure.main()
        self.assertEqual([c[:3] for c in self.calls], [('hyprctl', '-j', 'plugin')])

    def test_disabling_restores_the_hyprpm_plugin(self):
        self.load(ensure.PATCHED_VERSION, '/cache/patched.so')
        ensure.main()
        commands = [c for c in self.calls if c[:2] == ('hyprctl', 'plugin')]
        self.assertEqual(commands[0], ('hyprctl', 'plugin', 'unload', '/cache/patched.so'))
        self.assertEqual(commands[1], ('hyprctl', 'plugin', 'load', str(ensure.stock_library())))
        self.assertEqual(self.calls[-1], ('hyprctl', 'reload'))
        self.assertFalse((self.root / 'cache/hyprbars-hover/loaded-path').exists())

    def test_failed_restore_puts_the_patched_plugin_back(self):
        self.load(ensure.PATCHED_VERSION, '/cache/patched.so')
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


if __name__ == '__main__':
    unittest.main()
