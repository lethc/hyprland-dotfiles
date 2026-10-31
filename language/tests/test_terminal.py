"""Terminal policy is independent from desktop preferences and survives switches."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('terminal_language_manager', ROOT / 'language/manager.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class TerminalLanguageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.state = self.root / 'state/hypr-language'
        self.manager = module.Manager(home=self.root, config=self.root / 'config', state=self.state, runtime=False)
        locale_patch = patch.object(self.manager, 'installed_locales', return_value={'es_esutf8', 'en_gbutf8', 'c', 'cutf8'})
        locale_patch.start()
        self.addCleanup(locale_patch.stop)

    def test_old_preferences_follow_interface_without_writing(self):
        self.assertEqual(self.manager.snapshot()['terminalMode'], 'interface')
        self.assertFalse(self.state.exists())

    def test_terminal_selection_never_changes_gui_or_runtime_environment(self):
        self.manager.set('es')
        gui_files = [p for p in self.manager.config.rglob('*') if p.is_file()]
        gui_files += [self.state / 'environment.sh', self.state / 'environment.conf']
        before = {p: p.read_bytes() for p in gui_files}
        self.manager.runtime = True
        with patch.object(module.subprocess, 'run', side_effect=AssertionError('Must not change session environment')):
            result = self.manager.set_terminal('original')
        self.assertEqual(result['code'], 'es')
        self.assertEqual(result['environment']['LC_MESSAGES'], 'es_ES.UTF-8')
        self.assertEqual(result['terminalEnvironment']['LC_MESSAGES'], 'C')
        self.assertEqual(result['terminalEnvironment']['LANG'], 'C.UTF-8')
        self.assertEqual(before, {p: p.read_bytes() for p in gui_files})

    def test_policy_survives_language_switches_and_installer_render(self):
        self.state.mkdir(parents=True)
        (self.state / 'current.json').write_text(json.dumps({'code': 'es', 'futurePreference': {'keep': True}}))
        self.manager.set_terminal('original')
        for code in ['en_GB', 'es']:
            result = self.manager.set(code)
            self.assertEqual(result['terminalMode'], 'original')
            self.assertEqual(result['terminalEnvironment']['LANGUAGE'], 'C')
            self.assertEqual(result['futurePreference'], {'keep': True})
        saved = (self.state / 'current.json').read_bytes()
        self.manager.render()
        self.assertEqual((self.state / 'current.json').read_bytes(), saved)
        self.assertIn('export LC_MESSAGES="C"', (self.state / 'terminal-environment.sh').read_text())
        self.manager.set_terminal('interface')
        result = self.manager.set('en_GB')
        self.assertEqual(result['terminalEnvironment']['LC_MESSAGES'], 'en_GB.UTF-8')
        self.assertEqual(result['futurePreference'], {'keep': True})

    def test_failed_preference_write_rolls_back_the_shell_override(self):
        self.manager.set('es')
        previous = {p: p.read_bytes() for p in [self.state / 'current.json', self.state / 'terminal-environment.sh']}
        original_write = module.atomic_write
        def fail(path, text):
            if path.name == 'current.json':
                raise OSError('disk failure')
            original_write(path, text)
        with patch.object(module, 'atomic_write', side_effect=fail):
            with self.assertRaises(OSError):
                self.manager.set_terminal('original')
        self.assertEqual(previous, {p: p.read_bytes() for p in previous})

    def test_invalid_mode_does_not_create_preferences(self):
        with self.assertRaises(ValueError):
            self.manager.set_terminal('unknown')
        self.assertFalse(self.state.exists())

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_real_shell_reloads_modes_preserves_regions_and_clears_lc_all(self):
        self.manager.set('es')
        env = {**os.environ, 'XDG_STATE_HOME': str(self.state.parent), 'LC_ALL': 'C', 'LC_NUMERIC': 'C'}
        script = '. "$1"; printf "%s\\n" "$LANG" "$LC_MESSAGES" "$LANGUAGE" "${LC_ALL-unset}" "$LC_NUMERIC"'
        for mode, expected in [('original', ['C.UTF-8', 'C', 'C', 'unset', 'C']),
                               ('interface', ['es_ES.UTF-8', 'es_ES.UTF-8', 'es_ES:es:en_GB:en', 'unset', 'C'])]:
            self.manager.set_terminal(mode)
            result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'language/terminal.sh')], env=env, capture_output=True, text=True, check=True)
            self.assertEqual(result.stdout.splitlines(), expected)

    @unittest.skipUnless(shutil.which('zsh'), 'Zsh unavailable')
    def test_zsh_hook_registration_preserves_existing_hooks_and_refreshes(self):
        self.manager.set('es')
        env = {**os.environ, 'XDG_STATE_HOME': str(self.state.parent)}
        # Exercise the exact registration block, without loading user plugins.
        source = (ROOT / 'dots/.zshrc').read_text()
        start = source.index('    autoload -Uz add-zsh-hook', source.index('# Terminal messages'))
        registration = source[start:source.index('elif [[', start)]
        script = '''. "$1"
preexec_functions=(old_hook)
precmd_functions=(old_hook)
old_hook() { :; }
''' + registration + '''
# Re-registering must not duplicate our hook or remove unrelated ones.
''' + registration + '''
print -r -- "${(j:,:)preexec_functions}" "${(j:,:)precmd_functions}"
cp "$2" "$XDG_STATE_HOME/hypr-language/terminal-environment.sh"
_hypr_terminal_language
print -r -- "$LC_MESSAGES" "$LANGUAGE"
'''
        original = self.root / 'original.sh'
        original.write_text(self.manager.terminal_shell_environment('es', 'original'))
        result = subprocess.run(['zsh', '-dfc', script, 'test', str(ROOT / 'language/terminal.sh'), str(original)], env=env, capture_output=True, text=True, check=True)
        self.assertEqual(result.stdout.splitlines(), ['old_hook,_hypr_terminal_language old_hook,_hypr_terminal_language', 'C C'])

    @unittest.skipUnless(shutil.which('pacman'), 'Pacman unavailable')
    def test_original_pacman_messages_match_the_untranslated_locale(self):
        env = {**os.environ, **self.manager.terminal_environment('es', 'original')}
        env.pop('LC_ALL', None)
        actual = subprocess.run(['pacman', '--help'], env=env, capture_output=True, check=True).stdout
        expected = subprocess.run(['pacman', '--help'], env={**env, 'LC_ALL': 'C'}, capture_output=True, check=True).stdout
        self.assertEqual(actual, expected)
        self.assertIn(b'usage:', actual.lower())


if __name__ == '__main__':
    unittest.main()
