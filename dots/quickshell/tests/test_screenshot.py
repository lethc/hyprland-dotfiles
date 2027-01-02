"""The files of a screenshot: what is frozen, cut, joined, copied and saved."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

from PIL import Image

SCRIPT = Path(__file__).resolve().parents[1] / 'scripts/screenshot.py'
# Stands in for every program that reaches the desktop, and notes what it was asked.
MOCK = '''#!/usr/bin/python3
import json, os, sys
from pathlib import Path
name, args = Path(sys.argv[0]).name, sys.argv[1:]
data = b''
if name == 'wl-copy':
    data = sys.stdin.buffer.read()
with open(os.environ['SHOT_LOG'], 'a') as log:
    log.write(json.dumps([name, *args, len(data)]) + '\\n')
if name == 'hyprctl':
    print(Path(os.environ['SHOT_ANSWERS'], args[-1] + '.json').read_text())
elif name == 'grim':
    from PIL import Image
    Image.new('RGBA', (40, 20), (200, 0, 0, 128)).save(args[-1]) if '-T' in args else Image.effect_noise((100, 50), 80).convert('RGB').save(args[-1])
elif name == 'tesseract':
    print('Hola' if args[1] == 'spa' else '')
elif name == 'xdg-user-dir':
    print(os.environ['HOME'])
'''
MONITORS = [{'name': 'A', 'focused': False, 'activeWorkspace': {'name': '1'}, 'specialWorkspace': {'name': ''}},
            {'name': 'B', 'focused': True, 'activeWorkspace': {'name': '2'}, 'specialWorkspace': {'name': 'special:notes'}}]


def client(identity, workspace, **changes):
    return {'stableId': identity, 'title': identity, 'class': 'app', 'at': [0, 0], 'size': [40, 20], 'workspace': {'name': workspace},
            'mapped': True, 'hidden': False, 'visible': True, 'floating': False, 'fullscreen': 0, 'pinned': False, **changes}


class ScreenshotTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / 'bin').mkdir()
        (self.root / 'answers').mkdir()
        mock = self.root / 'bin/mock'
        mock.write_text(MOCK)
        mock.chmod(0o755)
        for name in ('hyprctl', 'grim', 'wl-copy', 'paplay', 'tesseract', 'xdg-user-dir', 'gdbus', 'xdg-open'):
            (self.root / 'bin' / name).symlink_to(mock)
        self.answer(monitors=MONITORS, clients=[client('a1', '1')], cursorpos={'x': 5, 'y': 6})
        self.answer(**{'decoration:rounding': {'int': 8}})
        self.log = self.root / 'log'
        self.log.write_text('')
        self.env = {**os.environ, 'HOME': str(self.root), 'XDG_RUNTIME_DIR': str(self.root), 'PATH': f'{self.root}/bin:/usr/bin',
                    'SHOT_LOG': str(self.log), 'SHOT_ANSWERS': str(self.root / 'answers')}

    def answer(self, **answers):
        for name, value in answers.items():
            (self.root / 'answers' / f'{name}.json').write_text(json.dumps(value))

    def ask(self, *args, fails=False):
        args = [json.dumps(arg) if isinstance(arg, dict) else str(arg) for arg in args]
        done = subprocess.run(['python3', str(SCRIPT), *args], env=self.env, text=True, capture_output=True, timeout=30)
        self.assertEqual(done.returncode, 1 if fails else 0, done.stdout + done.stderr)
        return json.loads(done.stdout)

    def calls(self, name):
        # paplay goes on by itself.
        time.sleep(.15)
        return [call for call in map(json.loads, self.log.read_text().splitlines()) if call[0] == name]

    def test_freezes_every_monitor_in_private(self):
        shot = self.ask('freeze')
        self.assertEqual(sorted(shot['outputs']), ['A', 'B'])
        self.assertEqual(shot['focused'], 'B')
        self.assertEqual(shot['pointer'], {'x': 5, 'y': 6})
        self.assertEqual(Path(shot['folder']).stat().st_mode & 0o777, 0o700)
        self.assertEqual(Image.open(shot['outputs']['A']).size, (100, 50))

    def test_windows_go_from_the_lowest_to_the_highest(self):
        self.answer(clients=[client('floating', '2', floating=True), client('special', 'special:notes'), client('tiled', '2'),
                             client('elsewhere', '7'), client('pinned', '7', pinned=True, floating=True), client('grouped', '1', visible=False),
                             client('unmapped', '1', mapped=False), client('full', '1', fullscreen=2)])
        windows = self.ask('freeze')['windows']
        self.assertEqual([window['id'] for window in windows], ['tiled', 'floating', 'full', 'special', 'pinned'])
        self.assertEqual({window['id']: window['rounding'] for window in windows}['full'], 0)
        self.assertEqual(windows[0]['rounding'], 8)

    def test_a_region_is_exactly_its_pixels_and_leaves_nothing_behind(self):
        shot = self.ask('freeze')
        expected = Image.open(shot['outputs']['A']).crop((10, 5, 70, 35))
        expected.load()
        result = self.ask('finish', {'folder': shot['folder'], 'screen': shot['outputs']['A'], 'box': [10, 5, 60, 30], 'copy': True})
        self.assertEqual((result['width'], result['height'], result['saved'], result['copied']), (60, 30, False, True))
        self.assertEqual(Image.open(result['file']).tobytes(), expected.tobytes())
        self.assertFalse(Path(shot['folder']).exists())
        self.assertEqual(self.calls('wl-copy')[0][1:], ['-t', 'image/png', Path(result['file']).stat().st_size])
        self.assertTrue(self.calls('paplay')[0][1].endswith('Grab.aif'))
        self.assertEqual(len(self.calls('paplay')), 1)

    def test_a_box_past_the_monitor_is_cut(self):
        shot = self.ask('freeze')
        result = self.ask('finish', {'folder': shot['folder'], 'screen': shot['outputs']['A'], 'box': [-5, 40, 50, 30]})
        self.assertEqual((result['width'], result['height']), (45, 10))

    def test_saves_with_a_name_of_its_own(self):
        names = []
        for _ in range(2):
            shot = self.ask('freeze')
            result = self.ask('finish', {'folder': shot['folder'], 'screen': shot['outputs']['A'], 'save': True})
            self.assertEqual(Path(result['file']).parent, self.root / 'Pictures/Screenshots')
            names.append(result['file'])
        self.assertEqual(len(set(names)), 2)
        self.assertEqual(len(list((self.root / 'Pictures/Screenshots').iterdir())), 2)
        self.assertEqual(self.calls('wl-copy'), [])

    def test_keeps_a_capture_that_was_only_copied(self):
        shot = self.ask('freeze')
        result = self.ask('finish', {'folder': shot['folder'], 'screen': shot['outputs']['A'], 'copy': True})
        kept = self.ask('keep', result['file'])
        self.assertTrue(kept['saved'])
        self.assertEqual(Path(kept['file']).read_bytes(), Path(result['file']).read_bytes())

    def test_backgrounds_of_a_window(self):
        window = {'id': '1a', 'width': 40, 'rounding': 8}
        for background, corner, centre in (('transparent', (0,), (200, 0, 0, 128)), ('#ffffff', (255, 255, 255), (227, 127, 127)), ('#000000', (0, 0, 0), (100, 0, 0))):
            with self.subTest(background):
                shot = self.ask('freeze')
                result = self.ask('finish', {'folder': shot['folder'], 'window': window, 'background': background})
                image = Image.open(result['file'])
                self.assertEqual(image.size, (40, 20))
                self.assertEqual(image.getpixel((0, 0))[-len(corner):], corner)
                self.assertEqual(image.getpixel((20, 10)), centre)
        shot = self.ask('freeze')
        real = self.ask('finish', {'folder': shot['folder'], 'window': window, 'background': 'real', 'screen': shot['outputs']['A'], 'box': [0, 0, 40, 20]})
        self.assertEqual(Image.open(real['file']).mode, 'RGB')

    def test_strips_are_joined_without_their_margin(self):
        shot = self.ask('freeze')
        strips = []
        for index, colour in enumerate(('red', 'lime')):
            file = Path(shot['folder'], f'strip-{index}.ppm')
            Image.new('RGB', (34, 12), colour).save(file)
            strips.append({'file': str(file), 'width': 30, 'height': 10 - index})
        image = Image.open(self.ask('finish', {'folder': shot['folder'], 'strips': strips})['file'])
        self.assertEqual(image.size, (30, 19))
        self.assertEqual([image.getpixel((29, row)) for row in (9, 10, 18)], [(255, 0, 0), (0, 255, 0), (0, 255, 0)])

    def test_a_long_picture_is_opened_in_tiles(self):
        source = self.root / 'long.png'
        Image.linear_gradient('L').resize((20, 9000)).convert('RGB').save(source)
        opened = self.ask('open', source)
        self.assertEqual([(tile['top'], tile['height']) for tile in opened['tiles']], [(0, 4096), (4096, 4096), (8192, 808)])
        self.assertEqual((opened['width'], opened['height']), (20, 9000))

    def test_reads_text(self):
        for language, text in (('spa', 'Hola'), ('eng', '')):
            shot = self.ask('freeze')
            self.log.write_text('')
            self.assertEqual(self.ask('read', {'folder': shot['folder'], 'screen': shot['outputs']['A'], 'box': [0, 0, 20, 20], 'language': language}), {'text': text})
            # With no text the clipboard keeps what it had, and nothing sounds like a success.
            self.assertEqual(len(self.calls('wl-copy')), 1 if text else 0)
            self.assertEqual(len(self.calls('paplay')), 1 if text else 0)
            self.assertFalse(Path(shot['folder']).exists())

    def test_only_touches_its_own_files(self):
        outside = self.root / 'mine'
        outside.mkdir()
        shot = self.ask('freeze')
        self.assertIn('error', self.ask('finish', {'folder': str(outside), 'screen': shot['outputs']['A']}, fails=True))
        self.assertTrue(outside.exists())
        self.assertIn('error', self.ask('finish', {'folder': shot['folder'], 'screen': '/etc/passwd'}, fails=True))

    def test_forgets_old_captures(self):
        shot = self.ask('freeze')
        old = time.time() - 2 * 24 * 3600
        os.utime(shot['folder'], (old, old))
        recent = self.ask('freeze')
        self.assertFalse(Path(shot['folder']).exists())
        self.assertTrue(Path(recent['folder']).exists())

    def test_says_what_failed(self):
        (self.root / 'bin/grim').unlink()
        (self.root / 'bin/grim').symlink_to('/usr/bin/false')
        self.assertIn('grim', self.ask('freeze', fails=True)['error'])


if __name__ == '__main__':
    unittest.main()
