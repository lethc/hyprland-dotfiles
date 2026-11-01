"""Icon indexing follows theme directories and ignores unusable symlinks."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from icon_runtime import icon_map, default_theme, selected_theme, managed_theme

class IconRuntimeTests(unittest.TestCase):
    def test_desktop_selection(self):
        with tempfile.TemporaryDirectory() as directory:
            state = Path(directory)
            self.assertEqual(selected_theme('current', 'light', state), 'Nirvana-Light')
            self.assertEqual(selected_theme('current', 'dark', state), 'Nirvana-Dark')
            self.assertEqual(selected_theme('kali', 'dark', state), 'Flat-Remix-Blue-Dark')
            self.assertEqual(selected_theme('deepin', 'light', state), 'SeviDDE-dark')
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
            self.assertEqual(default_theme(root),'SeviDDE-dark')
            (root/'icons-before-kali.json').write_text(json.dumps({'theme':'Previous-icons'}))
            self.assertEqual(default_theme(root),'Previous-icons')
