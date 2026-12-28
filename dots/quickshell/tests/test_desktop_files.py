"""Desktop folder worker: listing, naming and guarded file operations."""
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('desktop_files', ROOT / 'scripts/desktop-files.py')
desktop_files = importlib.util.module_from_spec(spec)
spec.loader.exec_module(desktop_files)


class DesktopFilesTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name)
        self.desktop = self.home / 'Desktop'
        self.templates = self.home / 'Templates'
        self.templates.mkdir()
        dirs = {'DESKTOP': self.desktop, 'TEMPLATES': self.templates}
        patcher = mock.patch.object(desktop_files, 'user_directory', lambda key, fallback: dirs[key])
        patcher.start()
        self.addCleanup(patcher.stop)
        self.addCleanup(self.tmp.cleanup)
        self.worker = desktop_files.Worker({})
        self.events = []
        self.worker.emit = lambda kind, **data: self.events.append(dict(type=kind, **data))
        self.worker.queue_thumbnail = lambda path, st: None

    def names(self):
        return sorted(item['name'] for item in self.worker.listing())

    def test_unique_names_keep_extensions(self):
        (self.desktop / 'nota.txt').write_text('')
        (self.desktop / 'nota (2).txt').write_text('')
        (self.desktop / 'pack.tar.gz').write_text('')
        self.assertEqual(desktop_files.unique_path(self.desktop, 'nota.txt').name, 'nota (3).txt')
        self.assertEqual(desktop_files.unique_path(self.desktop, 'pack.tar.gz').name, 'pack (2).tar.gz')
        self.assertEqual(desktop_files.unique_path(self.desktop, 'otra').name, 'otra')

    def test_name_validation(self):
        for bad in ('', '.', '..', 'a/b', 'x' * 256, 'a\0b'):
            self.assertFalse(desktop_files.valid_name(bad), bad)
        self.assertTrue(desktop_files.valid_name('Informe final.pdf'))

    def test_classification(self):
        self.assertEqual(desktop_files.classify('inode/directory', True, ''), 'folders')
        self.assertEqual(desktop_files.classify('application/x-desktop', False, 'desktop'), 'apps')
        self.assertEqual(desktop_files.classify('image/png', False, 'png'), 'pictures')
        self.assertEqual(desktop_files.classify('video/mp4', False, 'mp4'), 'videos')
        self.assertEqual(desktop_files.classify('audio/mpeg', False, 'mp3'), 'music')
        self.assertEqual(desktop_files.classify('application/pdf', False, 'pdf'), 'documents')
        self.assertEqual(desktop_files.classify('text/markdown', False, 'md'), 'documents')
        self.assertEqual(desktop_files.classify('application/zip', False, 'zip'), 'others')

    def test_listing_hides_dotfiles_and_reads_launchers(self):
        (self.desktop / '.oculto').write_text('')
        (self.desktop / 'foto.png').write_bytes(b'')
        (self.desktop / 'Carpeta').mkdir()
        (self.desktop / 'app.desktop').write_text('[Desktop Entry]\nName=Mi App\nIcon=firefox\nExec=rm -rf /\n')
        os.symlink(self.desktop / 'nada', self.desktop / 'roto')
        items = {item['name']: item for item in self.worker.listing()}
        self.assertNotIn('.oculto', items)
        self.assertEqual(items['app.desktop']['label'], 'Mi App')
        self.assertEqual(items['app.desktop']['icons'][0], 'firefox')
        self.assertEqual(items['app.desktop']['kind'], 'apps')
        self.assertTrue(items['Carpeta']['dir'])
        self.assertEqual(items['foto.png']['kind'], 'pictures')
        self.assertTrue(items['foto.png']['image'])
        self.assertTrue(items['roto']['link'] and items['roto']['broken'])
        self.assertFalse(items['roto']['image'])

    def test_small_file_manager_previews_only_stand_in_for_a_sharp_one(self):
        cache = self.home / 'cache'
        queued = []
        self.worker.queue_thumbnail = lambda path, st: queued.append(path.name)
        photo = self.desktop / 'foto.jpg'
        photo.write_bytes(b'x')
        (self.desktop / 'logo.svg').write_text('<svg/>')
        name = desktop_files.hashlib.md5(desktop_files.file_uri(photo).encode()).hexdigest() + '.png'

        def thumb():
            return next(item for item in self.worker.listing() if item['name'] == 'foto.jpg')['thumb']
        with mock.patch.object(desktop_files, 'CACHE', cache):
            small = cache / 'thumbnails/normal' / name
            small.parent.mkdir(parents=True)
            small.write_bytes(b'')
            self.assertEqual(thumb(), small.as_uri())
            self.assertEqual(queued, ['foto.jpg'])
            # The one made here belongs to this version of the file.
            self.worker.thumbs[(str(photo), photo.stat().st_mtime_ns)] = 'file:///sharp.png'
            self.assertEqual(thumb(), 'file:///sharp.png')
            os.utime(photo, ns=(1, 1))
            self.assertEqual(thumb(), small.as_uri())
            queued.clear()
            large = cache / 'thumbnails/large' / name
            large.parent.mkdir(parents=True)
            large.write_bytes(b'')
            self.assertEqual(thumb(), large.as_uri())
            self.assertEqual(queued, [])

    @unittest.skipUnless(shutil.which('magick') and shutil.which('ffmpeg'), 'needs ImageMagick and ffmpeg')
    def test_previews_are_sharp_and_leave_nothing_half_made(self):
        thumbs = self.home / 'thumbs'

        def make(name, *command):
            path = self.desktop / name
            subprocess.run([*command, str(path)], check=True, capture_output=True)
            return path

        def size(path):
            uri = desktop_files.render_thumbnail(path, 1, thumbs)
            if not uri:
                return None
            return struct.unpack('>II', Path(desktop_files.unquote(uri[7:])).read_bytes()[16:24])
        self.assertEqual(size(make('grande.jpg', 'magick', '-size', '1500x2400', 'xc:red')), (320, 512))
        self.assertEqual(size(make('chica.png', 'magick', '-size', '40x20', 'xc:red')), (40, 20))
        odd = self.desktop / 'a:b [1] %d.jpg'
        shutil.copy(self.desktop / 'grande.jpg', odd)
        self.assertEqual(size(odd), (320, 512))
        # Shorter than the second where the frame is usually taken.
        clip = make('corto.mp4', 'ffmpeg', '-f', 'lavfi', '-i', 'color=red:s=1280x720:d=0.4', '-pix_fmt', 'yuv420p')
        self.assertEqual(size(clip), (512, 288))
        broken = self.desktop / 'rota.png'
        broken.write_bytes(b'no es una imagen')
        self.assertIsNone(size(broken))
        self.assertEqual(list(thumbs.glob('*.part.png')), [])

    def test_new_folder_and_file_are_unique_and_request_rename(self):
        self.worker.handle({'action': 'newFolder', 'name': 'Nueva carpeta'})
        self.worker.handle({'action': 'newFolder', 'name': 'Nueva carpeta'})
        self.worker.handle({'action': 'newFile', 'name': 'Nuevo documento.txt'})
        self.assertEqual(self.names(), ['Nueva carpeta', 'Nueva carpeta (2)', 'Nuevo documento.txt'])
        created = [e for e in self.events if e['type'] == 'created']
        self.assertEqual([e['name'] for e in created], ['Nueva carpeta', 'Nueva carpeta (2)', 'Nuevo documento.txt'])
        self.assertTrue(all(e['rename'] for e in created))

    def test_templates_only_from_template_directory(self):
        (self.templates / 'Hoja.ods').write_text('plantilla')
        outside = self.home / 'secreto.txt'
        outside.write_text('x')
        self.worker.handle({'action': 'newFile', 'template': str(self.templates / 'Hoja.ods')})
        self.assertEqual((self.desktop / 'Hoja.ods').read_text(), 'plantilla')
        self.worker.handle({'action': 'newFile', 'template': str(outside)})
        self.assertFalse((self.desktop / 'secreto.txt').exists())
        self.assertEqual(self.events[-1]['type'], 'error')

    def test_rename_rejects_conflicts_and_paths(self):
        (self.desktop / 'a.txt').write_text('')
        (self.desktop / 'b.txt').write_text('')
        self.worker.handle({'action': 'rename', 'path': str(self.desktop / 'a.txt'), 'name': 'b.txt'})
        self.assertEqual(self.events[-1]['type'], 'error')
        self.worker.handle({'action': 'rename', 'path': str(self.desktop / 'a.txt'), 'name': '../x.txt'})
        self.assertEqual(self.events[-1]['type'], 'error')
        self.worker.handle({'action': 'rename', 'path': str(self.desktop / 'a.txt'), 'name': 'c.txt'})
        self.assertIn({'type': 'renamed', 'from': 'a.txt', 'to': 'c.txt'}, self.events)
        self.assertEqual(self.names(), ['b.txt', 'c.txt'])

    def test_operations_refuse_paths_outside_desktop(self):
        outside = self.home / 'importante.txt'
        outside.write_text('x')
        with mock.patch.object(desktop_files.subprocess, 'run') as run:
            self.worker.handle({'action': 'trash', 'paths': [str(outside)]})
            run.assert_not_called()
        self.assertEqual(self.events[-1]['type'], 'error')
        self.worker.handle({'action': 'trash', 'paths': [str(self.desktop / '..' / 'importante.txt')]})
        self.assertTrue(outside.exists())

    def test_move_into_folder_skips_itself(self):
        (self.desktop / 'Destino').mkdir()
        (self.desktop / 'doc.txt').write_text('')
        self.worker.handle({'action': 'move', 'target': str(self.desktop / 'Destino'),
                            'paths': [str(self.desktop / 'doc.txt'), str(self.desktop / 'Destino')]})
        self.assertTrue((self.desktop / 'Destino' / 'doc.txt').exists())
        self.assertTrue((self.desktop / 'Destino').is_dir())
        self.assertEqual(self.names(), ['Destino'])

    def test_trash_uses_gio_with_separator(self):
        (self.desktop / '-rf').write_text('')
        with mock.patch.object(desktop_files.subprocess, 'run') as run:
            run.return_value = mock.Mock(returncode=0, stderr='')
            self.worker.handle({'action': 'trash', 'paths': [str(self.desktop / '-rf')]})
        self.assertEqual(run.call_args.args[0], ['gio', 'trash', '--', str(self.desktop / '-rf')])

    def test_open_launches_desktop_entries_with_gio_launch(self):
        (self.desktop / 'app.desktop').write_text('[Desktop Entry]\nName=App\n')
        (self.desktop / 'doc.txt').write_text('')
        launched = []
        self.worker.launch = lambda args, cwd=None: launched.append(args)
        self.worker.handle({'action': 'open', 'paths': [str(self.desktop / 'app.desktop'), str(self.desktop / 'doc.txt')]})
        self.assertEqual(launched, [['gio', 'launch', str(self.desktop / 'app.desktop')],
                                    ['gio', 'open', str(self.desktop / 'doc.txt')]])

    def test_paste_copies_uri_list_with_unique_names(self):
        source = self.home / 'foto 1.png'
        source.write_bytes(b'png')
        (self.desktop / 'foto 1.png').write_bytes(b'old')

        def fake_run(args, **kwargs):
            if args[:2] == ['wl-paste', '--list-types']:
                return mock.Mock(returncode=0, stdout='text/uri-list\ntext/plain\n')
            if args[0] == 'wl-paste':
                return mock.Mock(returncode=0, stdout=b'file:///' + str(source)[1:].replace(' ', '%20').encode() + b'\r\n')
            raise AssertionError(args)
        with mock.patch.object(desktop_files.subprocess, 'run', side_effect=fake_run):
            self.worker.handle({'action': 'paste'})
        self.assertEqual((self.desktop / 'foto 1 (2).png').read_bytes(), b'png')
        self.assertTrue(source.exists())
        self.assertIn('foto 1 (2).png', [e for e in self.events if e['type'] == 'pasted'][0]['names'])


if __name__ == '__main__':
    unittest.main()
