"""The dark theme uses Sevi UI, Deepin sidebar and original colored artwork."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from nirvana_interface import apply_interface


class InterfaceTests(unittest.TestCase):
    def test_sevi_precedes_legacy_ui_without_changing_light_or_artwork(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            def put(name, data):
                path = root/name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
                return path
            sevi = b'<svg xmlns="http://www.w3.org/2000/svg"><path d="M1 1h3v3z"/></svg>'
            for name in ('edit-copy', 'go-jump-today', 'view-calendar-day'):
                put('Nirvana-Interface/actions/16/'+name+'.svg', sevi)
                put('Nirvana/apps/16/'+name+'.png', b'legacy UI raster')
                put('Nirvana-Dark/actions/16/'+name+'.svg', b'legacy UI SVG')
            put('Nirvana-Interface/index.theme', b'[Icon Theme]\nName=Nirvana-Interface\n')
            light = put('Nirvana-Light/actions/16/edit-copy.svg', b'unchanged light')
            folder = put('Nirvana/places/48/folder-documents.png', b'colored folder')
            app = put('Nirvana/apps/48/dolphin.png', b'file manager artwork')
            glyph = put('Nirvana-Fallback/places/16/user-home-symbolic.svg', sevi)
            put('Nirvana-Dark/index.theme', b'[Icon Theme]\nInherits=Nirvana,Nirvana-Fallback\n')
            for _ in range(2):
                apply_interface(root)
                dark = root/'Nirvana-Dark'
                index = (dark/'index.theme').read_text()
                self.assertIn('Inherits=Nirvana-Interface,hicolor', index)
                self.assertNotIn('Nirvana-Fallback', index)
                self.assertFalse((dark/'actions').exists())
                for name in ('edit-copy', 'go-jump-today', 'view-calendar-day'):
                    self.assertFalse((dark/'apps/16'/(name+'.png')).exists())
                    self.assertEqual((root/'Nirvana-Interface/actions/16'/(name+'.svg')).read_bytes(), sevi)
                self.assertEqual((dark/'places/48/folder-documents.png').resolve(), folder)
                self.assertEqual((dark/'apps/48/dolphin.png').resolve(), app)
                self.assertIn('#e8edf5', (dark/'places/scalable/user-home-symbolic.svg').read_text())
                self.assertEqual(light.read_bytes(), b'unchanged light')
                self.assertEqual(glyph.read_bytes(), sevi)
