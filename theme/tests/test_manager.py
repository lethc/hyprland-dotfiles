import importlib.util
import json
from datetime import datetime
from pathlib import Path
import tempfile
import unittest
import sys
import shutil

CORE = Path(__file__).resolve().parents[1]
# Use the persistent source renderer but keep every test output private.
sys.path.insert(0, str(CORE))
import adapters
spec = importlib.util.spec_from_file_location('theme_manager', CORE / 'theme-manager.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ThemeTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.state = Path(self.temp.name)
        config = self.state / "source"
        # The adaptive palette is generated from the live wallpaper: not a fixture.
        shutil.copytree(CORE, config, ignore=shutil.ignore_patterns("__pycache__", "tests", "wallpaper.json"))
        self.manager = module.Manager(config, self.state, no_runtime=True)

    def tearDown(self):
        self.temp.cleanup()

    def test_kali_originals_shared_palette_and_preferences_survive_switches(self):
        path = self.manager.config.parent / 'dots/quickshell/state/appearance.json'
        module.json_write(path, {'desktopStyle':'current','unknown':42,'barMaterial':'clear'})
        self.manager.change('set', 'ocean')
        result = self.manager.desktop_style('kali')
        self.assertEqual(result['id'], 'kali-dark')
        self.assertEqual(result['iconTheme'], 'Flat-Remix-Blue-Dark')
        self.assertIn('gtk-icon-theme-name=Flat-Remix-Blue-Dark', (self.state/'generated/gtk3-settings.ini').read_text())
        self.assertEqual(result['colors']['background'], '#23252e')
        self.assertEqual(result['colors']['accent'], '#2777ff')
        self.assertFalse(result['automatic'])
        self.assertEqual(module.read_json(path)['unknown'], 42)
        # Re-selecting Kali must not replace the saved shared palette with Kali.
        self.manager.desktop_style('kali')
        self.assertEqual(self.manager.desktop_style('kali', 'shared')['id'], 'ocean')
        self.manager.desktop_style('kali', 'original')
        self.assertEqual(self.manager.desktop_style('deepin')['id'], 'ocean')
        self.assertEqual(module.read_json(path)['barMaterial'], 'clear')
        self.manager.change('set', 'rose-dawn')
        self.assertEqual(self.manager.desktop_style('kali')['id'], 'kali-light')
        self.manager.change('set', 'ocean')
        self.assertEqual(module.read_json(path)['desktopPaletteMode'], 'shared')
        self.assertEqual(self.manager.desktop_style('current')['id'], 'ocean')

    def test_kali_restores_schedule_and_rolls_back_preferences_on_failure(self):
        from unittest.mock import patch
        self.manager.change('auto', 'on')
        settings = self.manager.settings()
        self.manager.desktop_style('kali')
        self.manager.desktop_style('bottom')
        self.assertEqual(self.manager.settings(), settings)
        path = self.manager.config.parent / 'dots/quickshell/state/appearance.json'
        previous = module.read_json(path)
        with patch.object(self.manager, 'apply', side_effect=OSError('test failure')):
            with self.assertRaises(OSError):
                self.manager.desktop_style('kali')
        self.assertEqual(module.read_json(path), previous)
        with self.assertRaises(ValueError):
            self.manager.desktop_style('untrusted')

    def test_main_desktop_icon_theme_tracks_palette_and_style(self):
        self.assertEqual(self.manager.change('set', 'ocean')['iconTheme'], 'Nirvana-Dark')
        self.assertEqual(self.manager.change('set', 'rose-dawn')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.desktop_style('deepin')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.desktop_style('bottom')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.desktop_style('i3')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.change('set', 'ocean')['iconTheme'], 'Nirvana-Dark')
        self.assertEqual(self.manager.change('set', 'rose-dawn')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.desktop_icons('i3', family='sevi')['iconTheme'], 'SeviDDE')
        self.assertEqual(self.manager.desktop_icons('i3', family='nirvana')['iconTheme'], 'Nirvana-Light')
        self.assertEqual(self.manager.desktop_style('current')['iconTheme'], 'Nirvana-Light')
        self.assertIn('gtk-icon-theme-name=Nirvana-Light',
                      (self.state/'generated/gtk3-settings.ini').read_text())

    def wallpaper_image(self, name, colour, accent):
        from PIL import Image
        path = self.state / name
        image = Image.new('RGB', (80, 60), colour)
        image.paste(Image.new('RGB', (30, 20), accent), (5, 5))
        image.save(path)
        return str(path)

    def test_single_hue_wallpaper_still_offers_alternatives(self):
        from PIL import Image
        import wallpaper_palette
        # Shades of one navy blue: no other colours of its own.
        path = self.state / 'navy.png'
        image = Image.new('RGB', (60, 60), (31, 32, 92))
        image.paste(Image.new('RGB', (60, 30), (24, 29, 46)), (0, 30))
        image.save(path)
        result = wallpaper_palette.build(str(path), 'dark')
        self.assertEqual(len(result['variants']), wallpaper_palette.MAX_VARIANTS)
        accents = {variant['accent'] for variant in result['variants']}
        self.assertEqual(len(accents), wallpaper_palette.MAX_VARIANTS)
        for variant in result['variants']:
            self.assertGreaterEqual(wallpaper_palette.contrast(variant['accent'], variant['background']), 4.5)

    def test_wallpaper_colour_alternatives(self):
        from unittest.mock import patch
        from PIL import Image
        import wallpaper_palette
        # Blue sky with an orange sun and a green field: three seeds.
        path = self.state / 'landscape.png'
        image = Image.new('RGB', (90, 60), (40, 90, 200))
        image.paste(Image.new('RGB', (90, 20), (60, 170, 70)), (0, 40))
        image.paste(Image.new('RGB', (20, 15), (240, 140, 30)), (60, 5))
        image.save(path)
        shown = [str(path)]
        with patch.object(module.Manager, 'wallpaper', lambda manager: shown[0]):
            self.manager.change('set', 'ocean')
            result = self.manager.change('adaptive', 'on')
            self.assertEqual(result['variant'], 0)
            self.assertGreaterEqual(len(result['variants']), 3)
            automatic = result['colors']['accent']
            self.assertEqual(result['variants'][0]['accent'], automatic)
            # Picking an alternative keeps adapting, in the same mode, with its own accent.
            chosen = self.manager.change('variant', 2)
            self.assertEqual((chosen['id'], chosen['variant'], chosen['mode']), ('wallpaper', 2, 'dark'))
            self.assertEqual(chosen['colors']['accent'], result['variants'][2]['accent'])
            self.assertNotEqual(chosen['colors']['accent'], automatic)
            for variant in chosen['variants']:
                self.assertGreaterEqual(wallpaper_palette.contrast(variant['accent'], variant['background']), 4.5)
            # The choice survives scheduler ticks and the light/dark switch.
            self.assertEqual(self.manager.change('tick')['variant'], 2)
            self.assertEqual(self.manager.change('mode', 'light')['variant'], 2)
            # A new wallpaper starts again from the automatic palette.
            shown[0] = self.wallpaper_image('plain.png', (20, 40, 25), (90, 200, 60))
            self.assertEqual(self.manager.change('tick')['variant'], 0)
            # An alternative that does not exist falls back to automatic.
            self.assertEqual(self.manager.change('variant', 7)['variant'], 0)

    def test_adaptive_palette_follows_wallpaper_and_restores_previous_choice(self):
        from unittest.mock import patch
        import wallpaper_palette
        forest = self.wallpaper_image('forest.png', (20, 40, 25), (90, 200, 60))
        snow = self.wallpaper_image('snow.png', (240, 240, 245), (200, 40, 60))
        shown = [forest]
        with patch.object(module.Manager, 'wallpaper', lambda manager: shown[0]):
            # A light palette stays light, even with a dark wallpaper.
            self.manager.change('set', 'rose-dawn')
            result = self.manager.change('adaptive', 'on')
            self.assertEqual((result['id'], result['mode']), ('wallpaper', 'light'))
            self.assertTrue(result['adaptive'])
            colors = result['colors']
            self.assertGreaterEqual(wallpaper_palette.contrast(colors['text'], colors['background']), 7)
            self.assertGreaterEqual(wallpaper_palette.contrast(colors['accent'], colors['background']), 4.5)
            # A new wallpaper is picked up by the scheduler, in the same mode.
            shown[0] = snow
            result = self.manager.change('tick')
            self.assertEqual((result['source'], result['mode']), (snow, 'light'))
            # Turning it off goes back to the palette in use before.
            self.assertEqual(self.manager.change('adaptive', 'off')['id'], 'rose-dawn')
            # A dark palette stays dark, even with a bright wallpaper.
            self.manager.change('set', 'ocean')
            result = self.manager.change('adaptive', 'on')
            self.assertEqual(result['mode'], 'dark')
            colors = result['colors']
            self.assertGreaterEqual(wallpaper_palette.contrast(colors['text'], colors['background']), 7)
            # The schedule now switches the wallpaper colours between light and dark.
            result = self.manager.change('auto', 'on')
            self.assertTrue(result['adaptive'] and result['automatic'])
            self.assertEqual(result['id'], 'wallpaper')
            expected = self.manager.profiles[module.scheduled_theme(result)]['mode']
            self.assertEqual(result['mode'], expected)
            night = dict(self.manager.settings(), dayStart='00:00', nightStart='00:01')
            module.json_write(self.state / 'settings.json', night)
            with patch.object(module, 'scheduled_theme', lambda settings, now=None: settings['nightTheme']):
                self.assertEqual(self.manager.change('tick')['mode'], 'dark')
            with patch.object(module, 'scheduled_theme', lambda settings, now=None: settings['dayTheme']):
                self.assertEqual(self.manager.change('tick')['mode'], 'light')
                # Turning the schedule off keeps the mode shown now.
                result = self.manager.change('auto', 'off')
            self.assertEqual((result['id'], result['mode'], result['automatic']), ('wallpaper', 'light', False))
            self.assertEqual(self.manager.change('tick')['mode'], 'light')
            # Switching light/dark by hand keeps adapting and stops the schedule.
            self.manager.change('auto', 'on')
            result = self.manager.change('mode', 'toggle')
            self.assertEqual((result['id'], result['automatic']), ('wallpaper', False))
            flipped = result['mode']
            self.assertNotEqual(self.manager.change('mode', 'toggle')['mode'], flipped)
            self.assertEqual(self.manager.change('mode', 'dark')['mode'], 'dark')
            self.assertEqual(self.manager.change('tick')['mode'], 'dark')
            # Choosing another palette or cycling turns adaptation off.
            self.assertNotEqual(self.manager.change('cycle')['id'], 'wallpaper')
            self.assertFalse(self.manager.settings()['adaptive'])
            self.assertTrue(self.manager.change('set', 'wallpaper')['adaptive'])
            # At login the wallpaper daemon may not answer yet: the last
            # wallpaper colours stay instead of the scheduled palette.
            self.manager.change('auto', 'on')
            with patch.object(module.Manager, 'wallpaper', lambda manager: None):
                result = self.manager.change('tick')
            self.assertEqual((result['id'], result['source']), ('wallpaper', snow))
            self.assertFalse(self.manager.change('set', 'ocean')['adaptive'])
        # Without adaptation, light/dark picks the schedule's palette for that mode.
        self.assertEqual(self.manager.change('mode', 'light')['id'], self.manager.settings()['dayTheme'])
        self.assertEqual(self.manager.change('mode', 'toggle')['id'], self.manager.settings()['nightTheme'])
        self.manager.change('set', 'ocean')
        with patch.object(module.Manager, 'wallpaper', lambda manager: None):
            with self.assertRaises(ValueError):
                self.manager.change('adaptive', 'on')
            self.assertEqual(self.manager.status()['id'], 'ocean')

    def test_time_boundaries(self):
        expected = {'06:59': 'rose-midnight', '07:00': 'rose-dawn',
                    '16:59': 'rose-dawn', '17:00': 'rose-midnight', '00:00': 'rose-midnight'}
        for clock, theme in expected.items():
            hour, minute = map(int, clock.split(':'))
            self.assertEqual(module.scheduled_theme(module.DEFAULTS, datetime(2026, 10, 11, hour, minute)), theme)
        swapped = module.DEFAULTS | {'dayStart': '20:00', 'nightStart': '06:00'}
        self.assertEqual(module.scheduled_theme(swapped, datetime(2026, 10, 11, 23)), 'rose-dawn')
        self.assertEqual(module.scheduled_theme(swapped, datetime(2026, 10, 11, 12)), 'rose-midnight')

    def test_manual_choice_survives_daemon_and_restart(self):
        result = self.manager.change('set', 'ocean')
        self.assertFalse(result['automatic'])
        self.manager.change('tick')
        restarted = module.Manager(self.manager.config, self.state, no_runtime=True)
        self.assertEqual(restarted.change('tick')['id'], 'ocean')
        result = restarted.change('auto', 'on')
        self.assertTrue(result['automatic'])
        self.assertEqual(result['id'], module.scheduled_theme(module.DEFAULTS))

    def test_invalid_selection_does_not_modify_active_theme(self):
        self.manager.change('set', 'dark')
        before = (self.state / 'current.json').read_bytes()
        with self.assertRaises(ValueError):
            self.manager.change('set', '../../invalid')
        self.assertEqual((self.state / 'current.json').read_bytes(), before)

    def test_noop_tick_does_not_trigger_consumers(self):
        self.manager.change('set', 'rose-midnight')
        path = self.state / 'current.json'
        before = path.stat().st_mtime_ns
        self.manager.change('tick')
        self.assertEqual(path.stat().st_mtime_ns, before)

    def test_deleted_output_is_repaired_on_next_tick(self):
        self.manager.change('set', 'rose-midnight')
        path = self.state / 'generated/kitty.conf'
        path.unlink()
        self.manager.change('tick')
        self.assertTrue(path.is_file())

    def test_failed_runtime_reload_is_retried(self):
        self.manager.no_runtime = False
        from unittest.mock import Mock, patch
        self.manager.reload_apps = Mock(side_effect=[(['Temporary failure'], 'A', 'RoseMidnight-A'), ([], 'B', 'RoseMidnight-B')])
        # Not under test here, and it would write to the user's own icon themes.
        with patch('folder_tint.ensure', side_effect=lambda base, *args, **options: base):
            self.manager.change('set', 'rose-midnight')
            self.manager.change('tick')
            self.manager.change('tick')
        self.assertEqual(self.manager.reload_apps.call_count, 2)

    def test_daemon_retains_interval_on_invalid_settings(self):
        from unittest.mock import patch
        (self.state / 'settings.json').write_text('{"dayStart":"invalid"}')
        with patch.object(module.subprocess, 'run') as worker, \
                patch.object(module.time, 'sleep', side_effect=StopIteration) as sleep:
            worker.return_value.returncode = 0
            with self.assertRaises(StopIteration):
                self.manager.daemon()
        sleep.assert_called_once_with(module.DEFAULTS['intervalSeconds'])

    def test_daemon_uses_updated_icon_policy_without_reusing_imports(self):
        from unittest.mock import patch
        self.manager.change('set', 'deepin-dark')
        path = self.manager.config/'icon_runtime.py'
        path.write_text(path.read_text().replace("('Nirvana', 'Nirvana-Light', 'Nirvana-Dark')",
                                                "('Nirvana', 'Nirvana-Updated-Light', 'Nirvana-Updated-Dark')"))
        with patch.object(self.manager, 'change') as stale_apply, \
                patch.object(module.time, 'sleep', side_effect=StopIteration):
            with self.assertRaises(StopIteration):
                self.manager.daemon()
        stale_apply.assert_not_called()
        result = module.read_json(self.state/'current.json')
        self.assertEqual(result['iconTheme'], 'Nirvana-Updated-Dark')
        self.assertIn('gtk-icon-theme-name=Nirvana-Updated-Dark',
                      (self.state/'generated/gtk3-settings.ini').read_text())

    def test_palette_and_icon_selection_survive_scheduler_ticks(self):
        for palette, icons in [('deepin-light', 'Nirvana-Light'),
                               ('ocean', 'Nirvana-Dark'),
                               ('deepin-dark', 'Nirvana-Dark')]:
            with self.subTest(palette=palette):
                self.manager.change('set', palette)
                restarted = module.Manager(self.manager.config, self.state, no_runtime=True)
                result = restarted.daemon(once=True)
                self.assertIsNone(result)
                current = module.read_json(self.state/'current.json')
                self.assertEqual(current['id'], palette)
                self.assertEqual(current['iconTheme'], icons)

    def test_new_profiles_are_discovered_by_running_manager(self):
        from shutil import copytree
        config = self.state / 'config'
        copytree(CORE, config, ignore=lambda p, names: ['__pycache__'])
        running = module.Manager(config, self.state / 'active', no_runtime=True)
        profile = dict(running.profiles['ocean'])
        profile.update(id='new-preset', name='New preset')
        (config / 'palettes/new-preset.json').write_text(json.dumps(profile))
        result = running.change('set', 'new-preset')
        self.assertEqual(result['id'], 'new-preset')
        self.assertEqual(running.change('tick')['id'], 'new-preset')

    def test_all_palettes_render_matching_colors(self):
        for profile in self.manager.profiles.values():
            self.manager.change('set', profile['id'])
            result = json.loads((self.state / 'current.json').read_text())
            self.assertEqual(result['colors'], profile['colors'])
            generated = self.state / 'generated'
            for filename in ['kitty.conf', 'colors.lua', 'colors.env']:
                self.assertIn(profile['colors']['background'], (generated / filename).read_text())
            import tomllib
            yazi = tomllib.loads((generated / 'yazi-flavor.toml').read_text())
            self.assertEqual(yazi['mgr']['cwd']['fg'], profile['colors']['accent'])
            self.assertEqual(yazi['mode']['normal_main']['bg'], profile['colors']['accent'])
            zen = (generated / 'zen-userChrome.css').read_text()
            # Zen reads this file once, so it holds no colour: the roles are system colours that
            # Gecko resolves from the GTK theme, which changes with every palette, wallpaper and mode.
            self.assertIn('--zen-primary-color: var(--hypr-accent) !important', zen)
            self.assertIn('--hypr-accent: light-dark(AccentColor, AccentColorText);', zen)
            self.assertIn('color-scheme: light dark !important', zen)
            # The picked suggestion follows the palette, not the colour of Zen's workspace.
            self.assertRegex(zen, r'\.urlbarView-row\[selected\] \{[^}]*background-color: var\(--hypr-selection\) !important;')
            self.assertRegex(zen, r'\.urlbarView-row\[selected\] \*,[^}]*color: var\(--hypr-text\) !important;')
            # The only colours written out are the window buttons' (below the marker): Gecko has no
            # system keyword for them, so they are baked in and follow the palette at the next start.
            palette_part, buttons_part = zen.split('/* Window buttons:')
            self.assertNotRegex(palette_part, r'#[0-9a-fA-F]{6}\b')
            self.assertRegex(buttons_part, r'#[0-9a-fA-F]{6}\b')
            self.assertNotIn('{{', zen)

    def test_color_validation_and_new_profile_discovery(self):
        config = self.state / 'config'
        (config / 'palettes').mkdir(parents=True)
        from shutil import copytree
        copytree(CORE / 'palettes', config / 'palettes', dirs_exist_ok=True)
        profile = dict(self.manager.profiles['ocean'])
        profile.update(id='custom', name='Custom palette')
        (config / 'palettes/custom.json').write_text(json.dumps(profile))
        self.assertIn('custom', module.Manager(config, self.state).profiles)
        profile['colors'] = profile['colors'] | {'accent': 'malformed'}
        (config / 'palettes/custom.json').write_text(json.dumps(profile))
        with self.assertRaises(ValueError):
            module.Manager(config, self.state)

    def test_live_gtk3_palette_stays_regular_and_is_repaired(self):
        from shutil import copytree
        config = self.state / 'hypr/theme'
        copytree(CORE, config, ignore=lambda p, names: ['__pycache__'])
        base = config.parent / 'dots/gtk/RoseMidnight/gtk-3.0'
        base.mkdir(parents=True)
        (base / 'widgets.css').write_text('/* managed base */')
        user = base.parent / 'config/gtk-3.0'
        user.mkdir(parents=True)
        (user / 'gtk.css').write_text('@import url("../../gtk-3.0/gtk.css");')
        manager = module.Manager(config, self.state / 'active', no_runtime=True)
        manager.change('set', 'ocean')
        live = user / 'colors.css'
        self.assertFalse(live.is_symlink())
        self.assertIn('@define-color rm_background #101c24;', live.read_text())
        manager.change('set', 'rose-dawn')
        self.assertIn('@define-color rm_background #f5eff4;', live.read_text())
        live.unlink()
        live.symlink_to(manager.state / 'generated/gtk3-palette.css')
        manager.change('tick')
        self.assertTrue(live.is_file() and not live.is_symlink())


if __name__ == '__main__':
    unittest.main()
