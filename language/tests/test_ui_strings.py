import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'language'))
import manager
import ui_strings


class DesktopStringTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.m = manager.Manager(home=self.root, config=self.root / '.config', state=self.root / 'state', runtime=False)

    def test_catalogue_is_bilingual_and_named_ids_stay_stable(self):
        for key, pair in ui_strings.CATALOG.items():
            self.assertEqual(len(pair), 2, key)
            self.assertTrue(all(isinstance(value, str) and value for value in pair), key)
        self.assertEqual(ui_strings.text('battery.level', 'es', '20'), 'Nivel: 20%')
        self.assertEqual(ui_strings.text('battery.level', 'en_GB', '20'), 'Level: 20%')
        with self.assertRaises(KeyError):
            ui_strings.text('unknown.action', 'es')

    def test_daemon_helper_reads_each_new_preference(self):
        self.m.state.mkdir(parents=True)
        for code, wanted in [('es', 'Batería baja'), ('en_GB', 'Battery low'), ('es', 'Batería baja')]:
            (self.m.state / 'current.json').write_text(json.dumps({'code': code}))
            current = ui_strings.selected_code(home=self.root, config=self.m.config, state=self.m.state)
            self.assertEqual(ui_strings.text('battery.low', current), wanted)

    def test_rofi_values_are_rasi_strings_and_shell_keeps_quotes(self):
        for code, wanted in [('es', 'Buscar en Google'), ('en_GB', 'Search Google')]:
            env = self.m.environment(code)
            self.assertEqual(json.loads(env['HYPR_LANG_SEARCH_GOOGLE']), wanted)
            path = self.root / 'environment.sh'
            path.write_text(self.m.shell_environment(env))
            result = subprocess.check_output(['bash', '-c', '. "$1"; printf "%s" "$HYPR_LANG_SEARCH_GOOGLE"', 'test', str(path)], text=True)
            self.assertEqual(json.loads(result), wanted)

    @unittest.skipUnless(shutil.which('rofi'), 'native Rofi parser unavailable')
    def test_native_rofi_parser_accepts_both_languages_and_missing_env(self):
        for code, wanted in [('es', 'Buscar'), ('en_GB', 'Search'), (None, 'Buscar')]:
            env = {key: value for key, value in os.environ.items() if not key.startswith('HYPR_LANG_')}
            if code:
                env.update(self.m.environment(code))
            result = subprocess.run(['rofi', '-no-config', '-theme-str', 'entry { placeholder: env(HYPR_LANG_SEARCH, "Buscar"); }', '-dump-theme'], env=env, capture_output=True, text=True, check=True)
            self.assertNotIn('Failed to parse theme', result.stderr)
            self.assertRegex(result.stdout, r'placeholder:\s*"' + wanted + '"')

    def test_hyprlock_migration_keeps_authentication_geometry_and_colours(self):
        original = (ROOT / 'language/templates/hyprlock.conf.in').read_text()
        include = self.root / 'generated/hyprlock.conf'
        migrated = manager.hyprlock_preferences(original, include)
        again = manager.hyprlock_preferences(migrated, include)
        self.assertEqual(migrated, again)
        for critical in ['enabled = true', 'retry_delay = 250', 'hide_input = true', 'size = 20%, 8%', 'inner_color = $HYPR_THEME_BACKGROUND', 'position = 0, -20']:
            self.assertIn(critical, migrated)
        self.assertIn('placeholder_text = $HYPR_LANG_LOCK_PASSWORD', migrated)
        self.assertIn('fail_text = $HYPR_LANG_LOCK_DENIED', migrated)
        self.assertEqual(migrated.count('# BEGIN hypr-language'), 1)

    def test_lock_variants_and_bootstrap_do_not_change_chosen_language(self):
        self.m.installed_locales = lambda: {'es_esutf8', 'en_gbutf8'}
        self.m.state.mkdir(parents=True)
        current = self.m.state / 'current.json'
        current.write_text('{"code":"en_GB"}')
        self.m.render()
        self.assertEqual(json.loads(current.read_text()), {'code': 'en_GB'})
        for code, wanted in [('es', 'INTRODUZCA LA CONTRASEÑA'), ('en_GB', 'ENTER PASSWORD')]:
            self.m.set(code)
            include = self.m.state / 'generated/hyprlock.conf'
            self.assertIn(wanted, include.read_text())
            self.assertIn('lock.date', include.read_text())
            self.assertIn(str(include), (self.m.config / 'hypr/hyprlock.conf').read_text())
            self.assertEqual(self.m.snapshot()['code'], code)

    def test_web_menu_translates_prompts_without_changing_engine_or_url(self):
        config = self.root / '.config'
        config.mkdir()
        (config / 'hypr').symlink_to(ROOT, target_is_directory=True)
        bin_dir = self.root / 'bin'
        bin_dir.mkdir()
        counter = self.root / 'counter'
        log = self.root / 'arguments'
        target = self.root / 'url'
        rofi = bin_dir / 'rofi'
        rofi.write_text('#!/bin/bash\nprintf "%s\\n" "$*" >> "$UI_LOG"\nif [[ -f "$UI_COUNT" ]]; then printf "example query\\n"; else touch "$UI_COUNT"; cat >/dev/null; printf "g Google\\n"; fi\n')
        opener = bin_dir / 'xdg-open'
        opener.write_text('#!/bin/bash\nprintf "%s" "$1" > "$UI_URL"\n')
        rofi.chmod(0o755);opener.chmod(0o755)
        for code, prompt in [('es', 'Elegir buscador:'), ('en_GB', 'Choose search engine:')]:
            state = self.root / 'state-parent/hypr-language'
            state.mkdir(parents=True, exist_ok=True)
            (state / 'current.json').write_text(json.dumps({'code': code}))
            counter.unlink(missing_ok=True);log.unlink(missing_ok=True)
            env = {**os.environ, 'HOME': str(self.root), 'XDG_CONFIG_HOME': str(config), 'XDG_STATE_HOME': str(state.parent), 'PATH': str(bin_dir) + ':' + os.environ['PATH'], 'UI_COUNT': str(counter), 'UI_LOG': str(log), 'UI_URL': str(target)}
            subprocess.run(['bash', str(ROOT / 'dots/.scripts/backup_configs/legacy/rofi/websearch')], env=env, capture_output=True, check=True)
            self.assertIn(prompt, log.read_text())
            self.assertEqual(target.read_text(), 'https://www.google.com/search?q=example+query')


if __name__ == '__main__':
    unittest.main()
