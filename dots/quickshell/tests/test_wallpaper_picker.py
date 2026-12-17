"""The wallpaper picker's script lists images by mode and applies one safely."""
import importlib.util
import json
import os
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/wallpaper-picker.py'


def png():
    def chunk(kind, data):
        body = kind + data
        return struct.pack('>I', len(data)) + body + struct.pack('>I', zlib.crc32(body))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 1, 1, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(b'\x00\xff\x00\x00')) + chunk(b'IEND', b''))


def load():
    spec = importlib.util.spec_from_file_location('wallpaper_picker', SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class WallpaperPickerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / 'Wallpapers'
        files = {
            'light/Sunrise.jpg': b'jpg', 'light/Café Mañana.PNG': png(), 'dark/Night.png': png(),
            'sub/folder/dark/Deep dark.jpg': b'jpg', 'sub/folder/light/Deep light.webp': b'webp',
            'sub/folder/dark/odd.jpg!d': png(), 'light/clip.mp4': b'video', 'dark/loop.webm': b'video',
            'dark/notes.txt': b'text', 'loose.jpg': b'jpg', 'dark/.hidden.jpg': b'jpg',
        }
        for name, data in files.items():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        (self.root / '.cache').mkdir()
        (self.root / '.cache/skip.jpg').write_bytes(b'jpg')
        self.scripts = Path(self.temp.name) / 'scripts'
        (self.scripts / 'variables').mkdir(parents=True)
        self.log = Path(self.temp.name) / 'calls.log'
        for name, rel in (('set_env', 'variables/set_env'), ('wallpaper', 'wallpaper')):
            path = self.scripts / rel
            path.write_text(f'#!/bin/sh\necho "{name} $*" >> "{self.log}"\n')
            path.chmod(0o755)
        self.env = {**os.environ, 'WALLPAPER_PICKER_ROOT': str(self.root), 'WALLPAPER_PICKER_SCRIPTS': str(self.scripts)}

    def run_script(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=30)

    def test_lists_every_image_under_the_folder_with_the_mode_of_its_directory(self):
        result = self.run_script('list')
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(data['root'], str(self.root))
        rows = {Path(item['path']).relative_to(self.root).as_posix(): (item['mode'], item['name']) for item in data['items']}
        self.assertEqual(rows, {
            'light/Sunrise.jpg': ('light', 'Sunrise'),
            'light/Café Mañana.PNG': ('light', 'Café Mañana'),
            'dark/Night.png': ('dark', 'Night'),
            'sub/folder/dark/Deep dark.jpg': ('dark', 'Deep dark'),
            'sub/folder/light/Deep light.webp': ('light', 'Deep light'),
            'sub/folder/dark/odd.jpg!d': ('dark', 'odd.jpg!d'),
            'loose.jpg': ('', 'loose'),
        })
        self.assertTrue(all(set(item) == {'path', 'name', 'mode'} for item in data['items']))
        names = [item['name'].casefold() for item in data['items']]
        self.assertEqual(names, sorted(names))

    def test_a_missing_folder_is_reported(self):
        self.env['WALLPAPER_PICKER_ROOT'] = str(self.root / 'nowhere')
        result = self.run_script('list')
        self.assertEqual(result.returncode, 1)
        self.assertIn('No wallpaper folder', result.stderr)

    def test_apply_sets_the_saved_image_then_draws_it(self):
        target = self.root / 'dark/Night.png'
        result = self.run_script('apply', str(target))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.log.read_text().splitlines(), [f'set_env background {target}', 'wallpaper '])

    def test_apply_refuses_files_outside_the_folder_and_non_files(self):
        outside = Path(self.temp.name) / 'outside.png'
        outside.write_bytes(png())
        sneaky = self.root / 'light/../../outside.png'
        for path in (outside, sneaky, self.root / 'dark', self.root / 'dark/missing.png'):
            result = self.run_script('apply', str(path))
            self.assertEqual(result.returncode, 1, path)
            self.assertIn('Invalid wallpaper', result.stderr)
        self.assertFalse(self.log.exists())

    def test_random_picks_another_image_of_the_mode_and_applies_it(self):
        module = load()
        items = module.listing(self.root)
        dark = {item['path'] for item in items if item['mode'] == 'dark'}
        light = {item['path'] for item in items if item['mode'] == 'light'}
        self.assertTrue(dark and light)
        current = sorted(dark)[0]
        for _ in range(40):
            self.assertIn(module.pick(items, '', 'dark'), dark)
            self.assertIn(module.pick(items, '', 'light'), light)
            self.assertNotEqual(module.pick(items, current, 'all'), current)
            self.assertNotEqual(module.pick(items, current, 'dark'), current)
        only = [item for item in items if item['mode'] == 'light'][:1]
        self.assertEqual(module.pick(only, only[0]['path'], 'all'), only[0]['path'])
        with self.assertRaises(ValueError):
            module.pick(items, '', 'sepia')
        with self.assertRaises(ValueError):
            module.pick([], '')

        result = self.run_script('random', '--mode', 'light')
        self.assertEqual(result.returncode, 0, result.stderr)
        chosen = result.stdout.strip()
        self.assertIn(chosen, light)
        self.assertEqual(self.log.read_text().splitlines(), [f'set_env background {chosen}', 'wallpaper '])

    def test_random_follows_the_theme_in_use_unless_told_otherwise(self):
        module = load()
        items = module.listing(self.root)
        state = Path(self.temp.name) / 'state-home'
        (state / 'hypr-theme').mkdir(parents=True)
        old = os.environ.get('XDG_STATE_HOME')
        self.addCleanup(lambda: os.environ.__setitem__('XDG_STATE_HOME', old) if old is not None else os.environ.pop('XDG_STATE_HOME', None))
        os.environ['XDG_STATE_HOME'] = str(state)
        modes = {item['path']: item['mode'] for item in items}
        for theme, expected in (('light', 'light'), ('dark', 'dark')):
            (state / 'hypr-theme/current.json').write_text(json.dumps({'mode': theme}))
            self.assertEqual(module.theme_mode(), theme)
            for _ in range(30):
                self.assertEqual(modes[module.pick(items, '', 'auto')], expected)
        # The explicit modes ignore the theme, and so does an unreadable or odd state.
        (state / 'hypr-theme/current.json').write_text(json.dumps({'mode': 'light'}))
        self.assertEqual({modes[module.pick(items, '', 'dark')] for _ in range(30)}, {'dark'})
        for broken in ('{', json.dumps({'mode': 'sepia'}), json.dumps([1])):
            (state / 'hypr-theme/current.json').write_text(broken)
            self.assertEqual(module.theme_mode(), '')
            self.assertIn(modes[module.pick(items, '', 'auto')], {'light', 'dark', ''})
        (state / 'hypr-theme/current.json').unlink()
        self.assertEqual(module.theme_mode(), '')
        # A theme with no image of its mode falls back to every image.
        only_dark = [item for item in items if item['mode'] == 'dark']
        (state / 'hypr-theme/current.json').write_text(json.dumps({'mode': 'light'}))
        self.assertIn(module.pick(only_dark, '', 'auto'), {item['path'] for item in only_dark})

        env = {**self.env, 'XDG_STATE_HOME': str(state)}
        result = self.run_with(env, 'random')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(modes[result.stdout.strip()], 'light')

    def test_random_reports_a_missing_folder_and_an_empty_mode(self):
        result = self.run_script('random', '--root', str(self.root / 'nope'))
        self.assertEqual(result.returncode, 1)
        self.assertIn('No wallpaper folder', result.stderr)
        empty = Path(self.temp.name) / 'empty'
        (empty / 'dark').mkdir(parents=True)
        result = self.run_script('random', '--root', str(empty), '--mode', 'light')
        self.assertEqual(result.returncode, 1)
        self.assertIn('No wallpapers to choose from', result.stderr)
        self.assertFalse(self.log.exists())

    def settings_env(self):
        """The environment of someone who picked a folder in Settings: no forced root."""
        env = {key: value for key, value in self.env.items() if key != 'WALLPAPER_PICKER_ROOT'}
        env['WALLPAPER_PICKER_STATE'] = str(Path(self.temp.name) / 'state/wallpaper-picker.json')
        return env

    def run_with(self, env, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=env, capture_output=True, text=True, timeout=30)

    def test_the_folder_chosen_in_settings_is_the_one_listed_applied_and_picked_from(self):
        env = self.settings_env()
        other = Path(self.temp.name) / 'elsewhere'
        (other / 'dark').mkdir(parents=True)
        (other / 'dark/Only.png').write_bytes(png())
        (other / 'plain.png').write_bytes(png())

        result = self.run_with(env, 'set-folder', str(other))
        self.assertEqual(result.returncode, 0, result.stderr)
        info = json.loads(result.stdout)
        self.assertEqual((info['root'], info['custom'], info['exists'], info['count'], info['dark'], info['light'], info['error']), (str(other), True, True, 2, 1, 0, ''))
        self.assertEqual(json.loads(self.run_with(env, 'folder').stdout)['root'], str(other))

        listed = json.loads(self.run_with(env, 'list').stdout)
        self.assertEqual(listed['root'], str(other))
        self.assertEqual({item['name']: item['mode'] for item in listed['items']}, {'Only': 'dark', 'plain': ''})
        chosen = self.run_with(env, 'random', '--mode', 'dark')
        self.assertEqual(chosen.stdout.strip(), str(other / 'dark/Only.png'), chosen.stderr)
        self.assertEqual(self.run_with(env, 'apply', str(self.root / 'dark/Night.png')).returncode, 1)
        self.assertEqual(self.run_with(env, 'apply', str(other / 'plain.png')).returncode, 0)

        reset = json.loads(self.run_with(env, 'reset-folder').stdout)
        self.assertFalse(reset['custom'])
        self.assertEqual(reset['root'], reset['default'])
        self.assertFalse(Path(env['WALLPAPER_PICKER_STATE']).exists())

    def test_a_folder_that_does_not_exist_is_not_saved(self):
        env = self.settings_env()
        info = json.loads(self.run_with(env, 'set-folder', str(self.root / 'nowhere')).stdout)
        self.assertEqual((info['error'], info['custom']), ('missing', False))
        self.assertFalse(Path(env['WALLPAPER_PICKER_STATE']).exists())
        # A saved folder that is later removed is reported, and nothing is listed from it.
        gone = Path(self.temp.name) / 'gone'
        gone.mkdir()
        self.run_with(env, 'set-folder', str(gone))
        gone.rmdir()
        info = json.loads(self.run_with(env, 'folder').stdout)
        self.assertEqual((info['exists'], info['count'], info['custom']), (False, 0, True))
        self.assertEqual(self.run_with(env, 'list').returncode, 1)

    def test_the_folder_dialog_changes_nothing_when_cancelled_or_missing(self):
        env = self.settings_env()
        bin_dir = Path(self.temp.name) / 'zbin'
        bin_dir.mkdir()
        env['PATH'] = str(bin_dir)
        self.assertEqual(json.loads(self.run_with(env, 'choose-folder', 'Pick').stdout)['error'], 'zenity')
        zenity = bin_dir / 'zenity'
        zenity.write_text('#!/bin/sh\nexit 1\n')
        zenity.chmod(0o755)
        info = json.loads(self.run_with(env, 'choose-folder', 'Pick').stdout)
        self.assertEqual((info['error'], info['custom']), ('', False))
        zenity.write_text(f'#!/bin/sh\necho "{self.root}/dark"\n')
        info = json.loads(self.run_with(env, 'choose-folder', 'Pick').stdout)
        self.assertEqual((info['root'], info['custom'], info['count']), (str(self.root / 'dark'), True, 1))

    def test_the_current_wallpaper_comes_from_awww_or_the_saved_file(self):
        module = load()
        module.SCRIPTS = self.scripts
        saved = self.scripts / 'variables/temp/background'
        saved.parent.mkdir()
        saved.write_text('/saved/wall.jpg\n')
        bin_dir = Path(self.temp.name) / 'bin'
        bin_dir.mkdir()
        old_path = os.environ['PATH']
        self.addCleanup(os.environ.__setitem__, 'PATH', old_path)
        os.environ['PATH'] = str(bin_dir) + os.pathsep + old_path
        awww = bin_dir / 'awww'
        awww.write_text(': eDP-1: 1366x768, scale: 1, currently displaying: image: /live/shown.jpg\n'.join(['#!/bin/sh\necho "', '"\n']))
        awww.chmod(0o755)
        self.assertEqual(module.current_wallpaper(), '/live/shown.jpg')
        awww.write_text('#!/bin/sh\necho ": eDP-1: currently displaying: color: 000000"\n')
        self.assertEqual(module.current_wallpaper(), '/saved/wall.jpg')


if __name__ == '__main__':
    unittest.main()
