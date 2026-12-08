"""Dolphin sidebar and folder icons follow the Nirvana places theme."""
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from xml.dom import minidom

CORE = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('dolphin_places', CORE/'configure-dolphin.py')
profile = importlib.util.module_from_spec(spec)
spec.loader.exec_module(profile)


class DolphinProfileTests(unittest.TestCase):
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
