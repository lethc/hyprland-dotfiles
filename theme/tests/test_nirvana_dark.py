"""Dark contrast fixes preserve light artwork, cutouts and alias targets."""
import hashlib
from pathlib import Path
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from nirvana_dark import apply_dark_interface, dark_svg, INK


class DarkIconTests(unittest.TestCase):
    def test_muted_blue_foreground_and_css_become_readable(self):
        source = b'''<svg xmlns="http://www.w3.org/2000/svg"><defs><style>
            .ColorScheme-Text {color:#536076;}
            .ColorScheme-Highlight {color:#ffffff;}
            </style></defs><path class="ColorScheme-Text" style="fill:currentColor"
            d="M1 1h8v8H1z"/><path fill="#536076" opacity=".5" d="M0 0h1v1z"/></svg>'''
        result = dark_svg(source)
        self.assertIsNotNone(result)
        self.assertNotIn(b'#536076', result)
        self.assertIn(INK.encode(), result)
        self.assertIn(b'opacity=".5"', result)
        self.assertIn(b'fill:currentColor', result)

    def test_colored_artwork_and_real_white_cutouts_are_preserved(self):
        for shapes in ('<path fill="#006eff"/>',
                       '<path fill="#536076"/><path fill="#ffffff"/>',
                       '<defs><linearGradient id="g"/></defs><path fill="url(#g)"/>',
                       '<mask><path fill="white"/></mask>'):
            with self.subTest(shapes=shapes):
                self.assertIsNone(dark_svg(('<svg>'+shapes+'</svg>').encode()))

    def test_root_fill_none_is_retained_for_outline_icons(self):
        root = ET.fromstring(dark_svg(b'<svg fill="none" stroke="#536076"><path d="M0 0h5"/></svg>'))
        self.assertEqual(root.get('fill'), 'none')
        self.assertEqual(root.get('stroke'), INK)

    def test_overrides_are_isolated_from_light_and_shared_aliases(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            vector = b'<svg xmlns="http://www.w3.org/2000/svg"><path fill="#536076" d="M1 1h5v5z"/></svg>'
            for theme in ('Nirvana-Light', 'Nirvana-Dark', 'Nirvana-Fallback'):
                folder = root/theme/'actions/24'
                folder.mkdir(parents=True)
                (root/theme/'index.theme').write_text('[Icon Theme]\nName='+theme+'\nDirectories=actions/24\n')
                (folder/'configure.svg').write_bytes(vector)
            # Replacing this dark alias must not write through to the light file.
            path = root/'Nirvana-Dark/actions/24/configure.svg'
            path.unlink()
            path.symlink_to('../../../Nirvana-Light/actions/24/configure.svg')
            (root/'Nirvana-Fallback/actions/24/configure-disabled.svg').write_bytes(vector)
            place = root/'Nirvana-Fallback/places/16'
            place.mkdir(parents=True)
            (place/'user-home.svg').write_bytes(vector)
            artwork = root/'Nirvana/places/128'
            artwork.mkdir(parents=True)
            (artwork/'user-home.png').write_bytes(b'colored folder')
            untouched = {p: hashlib.sha256(p.read_bytes()).digest()
                         for theme in ('Nirvana-Light', 'Nirvana-Fallback', 'Nirvana')
                         for p in (root/theme).rglob('*') if p.is_file()}
            self.assertEqual(apply_dark_interface(root), 1)
            self.assertFalse(path.is_symlink())
            self.assertIn(INK.encode(), path.read_bytes())
            self.assertFalse((root/'Nirvana-Dark/places/16/user-home.svg').exists())
            self.assertFalse((path.parent/'configure-disabled.svg').exists())
            for p, digest in untouched.items():
                self.assertEqual(hashlib.sha256(p.read_bytes()).digest(), digest)
            before = path.stat().st_mtime_ns
            apply_dark_interface(root)
            self.assertEqual(path.stat().st_mtime_ns, before)
