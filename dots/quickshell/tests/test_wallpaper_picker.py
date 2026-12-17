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
            'Yeagerists/dark/Eren.jpg': b'jpg', 'Yeagerists/light/Mikasa.webp': b'webp',
            'Yeagerists/dark/odd.jpg!d': png(), 'light/clip.mp4': b'video', 'dark/loop.webm': b'video',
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

    def test_lists_images_with_mode_and_group(self):
        result = self.run_script('list')
        self.assertEqual(result.returncode, 0, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(data['root'], str(self.root))
        rows = {Path(item['path']).relative_to(self.root).as_posix(): (item['mode'], item['group'], item['name']) for item in data['items']}
        self.assertEqual(rows, {
            'light/Sunrise.jpg': ('light', '', 'Sunrise'),
            'light/Café Mañana.PNG': ('light', '', 'Café Mañana'),
            'dark/Night.png': ('dark', '', 'Night'),
            'Yeagerists/dark/Eren.jpg': ('dark', 'Yeagerists', 'Eren'),
            'Yeagerists/light/Mikasa.webp': ('light', 'Yeagerists', 'Mikasa'),
            'Yeagerists/dark/odd.jpg!d': ('dark', 'Yeagerists', 'odd.jpg!d'),
            'loose.jpg': ('', '', 'loose'),
        })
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
