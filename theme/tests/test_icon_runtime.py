"""Icon indexing follows theme directories and ignores unusable symlinks."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from icon_runtime import icon_map, selected_theme, managed_theme

class IconRuntimeTests(unittest.TestCase):
    def test_desktop_selection(self):
        with tempfile.TemporaryDirectory() as directory:
            state = Path(directory)
            self.assertEqual(selected_theme('current', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('current', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('kali', 'dark'), 'Flat-Remix-Blue-Dark')
            self.assertEqual(selected_theme('deepin', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('deepin', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('bottom', 'light'), 'Nirvana-Light')
            self.assertEqual(selected_theme('bottom', 'dark'), 'Nirvana-Dark')
            self.assertEqual(selected_theme('i3', 'dark'), 'SeviDDE-dark')
            self.assertEqual(selected_theme('i3', 'light'), 'SeviDDE')
            self.assertTrue(managed_theme('Nirvana-Dark'))

    def test_inheritance_child_override_size_priority_and_cycle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for theme, parent in [('Child', 'Parent'), ('Parent', 'Child')]:
                base = root/'icons'/theme
                for size in (16, 256):
                    folder = base/'apps'/str(size)
                    folder.mkdir(parents=True)
                    (folder/'same.png').write_bytes(b'png')
                (base/'apps/16/inherited.png').write_bytes(b'png')
                (base/'index.theme').write_text('[Icon Theme]\nDirectories=apps/16,apps/256\n'
                    f'Inherits={parent}\n[apps/16]\nSize=16\n[apps/256]\nSize=256\n')
            (root/'icons/Child/apps/16/inherited.png').unlink()
            with patch.dict(os.environ, {'XDG_DATA_HOME': str(root)}):
                result = icon_map('Child')
            self.assertIn('/Child/apps/256/same.png', result['same'])
            self.assertIn('/Parent/apps/16/inherited.png', result['inherited'])

    def test_index_priority_symlinks_and_previous_theme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            theme = root/'icons/Test-Flat'
            for folder in ['apps/scalable','places/scalable']:
                (theme/folder).mkdir(parents=True)
                (theme/folder/'same.svg').write_text('<svg/>')
            (theme/'index.theme').write_text('[Icon Theme]\nDirectories=places/scalable,apps/scalable\n')
            (theme/'apps/scalable/alias.svg').symlink_to('same.svg')
            (theme/'apps/scalable/missing.svg').symlink_to('absent.svg')
            with patch.dict(os.environ, {'XDG_DATA_HOME':str(root)}):
                result = icon_map('Test-Flat')
            self.assertIn('/apps/scalable/same.svg', result['same'])
            self.assertIn('alias',result)
            self.assertEqual(result['alias'], result['same'])
            self.assertNotIn('missing',result)
