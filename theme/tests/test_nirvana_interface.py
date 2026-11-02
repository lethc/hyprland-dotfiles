"""Both themes use Sevi UI, Deepin sidebar and original colored artwork."""
from pathlib import Path
import sys
import tempfile
import tarfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from nirvana_interface import apply_interface


class InterfaceTests(unittest.TestCase):
    def test_sevi_precedes_legacy_ui_in_both_modes_preserving_artwork(self):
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
            light_source = root/'light-source'
            (light_source/'actions/16').mkdir(parents=True)
            light_sevi = sevi.replace(b'<path ', b'<path fill="#222222" ')
            (light_source/'actions/16/edit-copy.svg').write_bytes(light_sevi)
            (light_source/'index.theme').write_text('[Icon Theme]\nName=Sevi\n[actions/16]\nSize=16\nType=Fixed\nContext=Actions\n')
            archive = root/'light.tar'
            with tarfile.open(archive, 'w') as package:
                for path in light_source.iterdir():
                    package.add(path, arcname=path.name)
            for _ in range(2):
                apply_interface(root, light_archive=archive)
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
                self.assertEqual(light.read_bytes(), light_sevi)
                self.assertIn('Inherits=Nirvana-Interface,hicolor', (root/'Nirvana-Light/index.theme').read_text())
                self.assertIn('#232629', (root/'Nirvana-Light/places/scalable/user-home-symbolic.svg').read_text())
                self.assertEqual(glyph.read_bytes(), sevi)
