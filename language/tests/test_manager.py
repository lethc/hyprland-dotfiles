import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

MODULE = Path(__file__).resolve().parents[1] / 'manager.py'
spec = importlib.util.spec_from_file_location('hypr_language', MODULE)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class LanguageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.manager = module.Manager(home=self.root, config=self.root / '.config', state=self.root / 'state', runtime=False)
        self.locales = patch.object(self.manager, 'installed_locales', return_value={'es_esutf8', 'en_gbutf8'})
        self.locales.start()
        self.addCleanup(self.locales.stop)

    def test_vscode_jsonc_preserves_comments_and_values(self):
        target = self.manager.home / '.vscode/argv.json'
        target.parent.mkdir(parents=True)
        target.write_text('// runtime options {\n{\n // keep this\n "password-store": "gnome",\n}\n')
        self.manager.set('es')
        self.assertIn('"locale": "es"', target.read_text())
        self.assertIn('// keep this', target.read_text())
        self.assertIn('"password-store": "gnome"', target.read_text())
        self.manager.set('en_GB')
        self.assertIn('"locale": "en"', target.read_text())
        self.assertEqual(target.read_text().count('"locale"'), 1)

    def test_symlinked_preferences_keep_their_link(self):
        target = self.root / 'original-config'
        target.write_text('[Formats]\nLANG=es_ES.UTF-8\n')
        link = self.manager.config / 'plasma-localerc'
        link.parent.mkdir(parents=True)
        link.symlink_to(target)
        self.manager.set('en_GB')
        self.assertTrue(link.is_symlink())
        self.assertIn('LANG=en_GB.UTF-8', target.read_text())

    def test_vscode_locale_in_comment_does_not_override_real_option(self):
        text = '// "locale": "fr"\n{"locale": "es", "other": true}\n'
        result = module.vscode_preferences(text, 'en_GB')
        self.assertIn('// "locale": "fr"', result)
        self.assertIn('{"locale": "en",', result)

    def test_status_is_read_only(self):
        self.manager.snapshot()
        self.assertFalse(self.manager.state.exists())

    def test_spanish_and_british_english_roundtrip(self):
        for code, locale in [('es', 'es_ES.UTF-8'), ('en_GB', 'en_GB.UTF-8'), ('es', 'es_ES.UTF-8')]:
            result = self.manager.set(code)
            self.assertEqual(result['environment']['LANG'], locale)
            self.assertEqual(result['environment']['LC_ALL'], '')
            self.assertEqual(self.manager.snapshot()['code'], code)
            self.assertIn('LC_MESSAGES="' + locale + '"', (self.manager.config / 'environment.d/90-hypr-language.conf').read_text())
            self.assertIn('export LANG="' + locale + '"', (self.manager.state / 'environment.sh').read_text())

    def test_other_settings_preserved_and_backed_up_once(self):
        path = self.manager.config / 'plasma-localerc'
        path.parent.mkdir(parents=True)
        original = '[Formats]\nLC_TIME=es_PE.UTF-8\nLANG=es_ES.UTF-8\n\n[Other]\nValue=7\n'
        path.write_text(original)
        self.manager.set('en_GB')
        self.assertIn('LC_TIME=es_PE.UTF-8', path.read_text())
        self.assertIn('Value=7', path.read_text())
        backup = self.manager.state / 'backups' / str(path).lstrip('/')
        self.assertEqual(backup.read_text(), original)
        self.manager.set('es')
        self.assertEqual(backup.read_text(), original)

    def test_browser_profiles_preserve_preferences(self):
        root = self.manager.config / 'zen'
        profile = root / 'test'
        profile.mkdir(parents=True)
        (root / 'profiles.ini').write_text('[Profile0]\nPath=test\nIsRelative=1\n[Profile1]\nPath=test\nIsRelative=1\n')
        prefs = profile / 'user.js'
        prefs.write_text('user_pref("privacy.test", true);\n')
        self.manager.set('es')
        self.manager.set('en_GB')
        text = prefs.read_text()
        self.assertIn('user_pref("privacy.test", true)', text)
        self.assertIn('"en-GB"', text)
        self.assertEqual(text.count(module.BEGIN), 1)
        self.assertEqual(self.manager.snapshot()['browserProfiles'], 1)

    def test_absolute_profile_and_missing_profile(self):
        root = self.manager.home / '.mozilla/firefox'
        root.mkdir(parents=True)
        external = self.root / 'external'
        external.mkdir()
        (root / 'profiles.ini').write_text(f'[Profile0]\nPath={external}\nIsRelative=0\n[Profile1]\nPath=missing\n')
        self.assertEqual(list(self.manager.profiles()), [external])

    def test_invalid_language_never_writes(self):
        with self.assertRaises(ValueError):
            self.manager.set('en_US')
        self.assertFalse(self.manager.state.exists())

    def test_missing_locale_never_writes_preferences(self):
        self.manager.installed_locales.return_value = {'c', 'cvtf8'}
        with self.assertRaises(ValueError):
            self.manager.set('es')
        self.assertFalse((self.manager.config / 'environment.d').exists())
        self.assertFalse((self.manager.state / 'current.json').exists())

    def test_failed_write_rolls_back_prior_files(self):
        target = self.manager.config / 'plasma-localerc'
        target.parent.mkdir(parents=True)
        target.write_text('[Formats]\nLANG=original\n')
        original_write = module.atomic_write
        def fail(path, text):
            if path.name == 'kdeglobals':
                raise OSError('disk failure')
            original_write(path, text)
        with patch.object(module, 'atomic_write', side_effect=fail):
            with self.assertRaises(OSError):
                self.manager.set('en_GB')
        self.assertEqual(target.read_text(), '[Formats]\nLANG=original\n')
        self.assertFalse((self.manager.state / 'environment.sh').exists())
        self.assertFalse((self.manager.state / 'current.json').exists())

    def test_runtime_failure_is_reported_not_successfully_hidden(self):
        self.manager.runtime = True
        with patch.dict('os.environ', {'HYPRLAND_INSTANCE_SIGNATURE': 'test'}), patch.object(module.subprocess, 'run') as run:
            run.return_value.returncode = 1
            run.return_value.stderr = 'failure'
            result = self.manager.set('es')
        self.assertEqual(len(result['warnings']), 3)
        self.assertEqual(result['code'], 'es')

    def test_broken_browser_block_prevents_any_changes(self):
        root = self.manager.config / 'zen'
        (root / 'test').mkdir(parents=True)
        (root / 'profiles.ini').write_text('[Profile0]\nPath=test\n')
        (root / 'test/user.js').write_text(module.BEGIN)
        with self.assertRaises(ValueError):
            self.manager.set('en_GB')
        self.assertFalse((self.manager.state / 'current.json').exists())

    def test_browser_preferences_do_not_corrupt_backslashes(self):
        source = 'user_pref("path", "C:\\\\test");\n'
        text = module.browser_preferences(source, 'es-ES')
        self.assertTrue(text.startswith(source))


if __name__ == '__main__':
    unittest.main()
