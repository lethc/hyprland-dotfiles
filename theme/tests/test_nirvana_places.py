"""Sidebar glyphs stay distinct from colored folders and preserve user data."""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from xml.dom import minidom

CORE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(CORE))
from nirvana_places import apply_places
spec = importlib.util.spec_from_file_location('dolphin_places', CORE/'configure-dolphin.py')
profile = importlib.util.module_from_spec(spec)
spec.loader.exec_module(profile)


class PlacesTests(unittest.TestCase):
    @patch('nirvana_places.subprocess.run')
    def test_small_device_pngs_keep_large_colored_artwork(self, render):
        render.return_value.stdout = b'monochrome PNG'
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root/'Nirvana-Fallback/devices/16/drive-harddisk-symbolic.svg'
            source.parent.mkdir(parents=True)
            source.write_bytes(b'<svg xmlns="http://www.w3.org/2000/svg"><path fill="black" d="M1 1h8v8z"/></svg>')
            original = root/'Nirvana/devices/48/drive-harddisk.png'
            original.parent.mkdir(parents=True)
            original.write_bytes(b'original colored drive')
            for mode in ('Light', 'Dark'):
                theme = root/('Nirvana-'+mode)
                theme.mkdir()
                (theme/'index.theme').write_text('[Icon Theme]\nName='+theme.name+'\nDirectories=\n')
            apply_places(root)
            for mode in ('Light', 'Dark'):
                theme = root/('Nirvana-'+mode)
                for size in (16, 22, 24):
                    self.assertEqual((theme/'devices'/str(size)/'drive-harddisk.png').read_bytes(), b'monochrome PNG')
                self.assertEqual((theme/'devices/48/drive-harddisk.png').resolve(), original)
                self.assertIn('[devices/22]', (theme/'index.theme').read_text())
            self.assertEqual(original.read_bytes(), b'original colored drive')

    def test_original_symbolic_shapes_and_colored_folder_names_are_separate(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            original = root/'Nirvana-Fallback/places/16/user-home-symbolic.svg'
            original.parent.mkdir(parents=True)
            data = b'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><defs><style>
                .ColorScheme-Text { color:rgba(0,0,0,0.7); }</style></defs>
                <path class="ColorScheme-Text" fill="currentColor" d="M1 1h9v9H1z"/></svg>'''
            original.write_bytes(data)
            for variant in ('Nirvana-Light', 'Nirvana-Dark'):
                theme = root/variant
                theme.mkdir()
                (theme/'index.theme').write_text('[Icon Theme]\nName='+variant+'\nDirectories=\n')
                folder = theme/'places/48/user-home.png'
                folder.parent.mkdir(parents=True)
                folder.write_bytes(b'colored artwork')
            self.assertEqual(apply_places(root), 2)
            self.assertEqual(original.read_bytes(), data)
            for variant, ink in [('Nirvana-Light', '#232629'), ('Nirvana-Dark', '#e8edf5')]:
                theme = root/variant
                self.assertIn(ink, (theme/'places/scalable/user-home-symbolic.svg').read_text())
                self.assertIn('Type=Scalable', (theme/'index.theme').read_text())
                self.assertEqual((theme/'places/48/user-home.png').read_bytes(), b'colored artwork')

    def test_bookmark_order_urls_titles_and_custom_icons_survive(self):
        source = b'''<?xml version="1.0"?><!DOCTYPE xbel><xbel xmlns:b="http://www.freedesktop.org/standards/desktop-bookmarks">
        <bookmark href="file:///home/test"><title>Mi inicio</title><info><b:icon name="user-home"/></info></bookmark>
        <bookmark href="file:///work"><title>Trabajo</title><info><b:icon name="folder-favorites"/></info></bookmark></xbel>'''
        output, count = profile.sidebar_xml(source)
        self.assertEqual(count, 1)
        document = minidom.parseString(output)
        bookmarks = document.getElementsByTagName('bookmark')
        self.assertEqual([b.getAttribute('href') for b in bookmarks], ['file:///home/test', 'file:///work'])
        self.assertEqual(bookmarks[0].getElementsByTagName('title')[0].firstChild.data, 'Mi inicio')
        self.assertIn(b'name="folder-favorites"', output)
        self.assertIn(b'name="user-home-symbolic"', output)
        self.assertEqual(profile.sidebar_xml(output), (output, 0))

    @patch.object(profile.os, 'getxattr', return_value=b'[Dolphin]\nSortRole=name\nPreviewsShown=true\n')
    @patch.object(profile.os, 'setxattr')
    def test_folder_icons_keep_other_properties_and_back_up_custom_artwork(self, set_attribute, _):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            home = root/'home';home.mkdir()
            (home/'Pictures').mkdir()
            original = '[Desktop Entry]\nIcon=/icons/mega.png\nComment=Conservar\n'
            (home/'Pictures/.directory').write_text(original)
            result = profile.configure(home, root/'data', root/'state')
            text = (home/'Pictures/.directory').read_text()
            self.assertIn('Icon=folder-pictures', text)
            self.assertIn('Comment=Conservar', text)
            self.assertEqual(result['folderMetadata'], 1)
            self.assertIn('/icons/mega.png', Path(result['backup']).read_text())
            view = set_attribute.call_args.args[2].decode()
            self.assertIn('PreviewsShown=false', view)
            self.assertIn('SortRole=name', view)
            self.assertEqual(set_attribute.call_args.args[0], home)
