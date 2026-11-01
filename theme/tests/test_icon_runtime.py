"""Icon indexing follows theme directories and ignores unusable symlinks."""
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from icon_runtime import icon_map, default_theme

class IconRuntimeTests(unittest.TestCase):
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
            self.assertNotIn('missing',result)
            self.assertEqual(default_theme(root),'SeviDDE-dark')
            (root/'icons-before-kali.json').write_text(json.dumps({'theme':'Previous-icons'}))
            self.assertEqual(default_theme(root),'Previous-icons')
