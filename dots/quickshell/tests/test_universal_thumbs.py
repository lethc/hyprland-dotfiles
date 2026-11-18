"""File-type icons and previews for universal search results."""
import importlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts'))
import universal_thumbs as thumbs  # noqa: E402

FFMPEG = shutil.which('ffmpeg')
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class IconTests(unittest.TestCase):
    def setUp(self):
        self.home = tempfile.TemporaryDirectory()
        data = Path(self.home.name) / 'share'
        for rel in ['Nirvana/mimetypes/96/application-pdf.png', 'Nirvana/mimetypes/48/x-office-spreadsheet.png',
                    'Nirvana/places/96/folder.png', 'Nirvana/places/96/folder-downloads.png',
                    'Nirvana-Fallback/mimetypes/64/audio-x-generic.png']:
            target = data / 'icons' / rel
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b'png')
        self.env = mock.patch.dict(os.environ, {'XDG_DATA_HOME': str(data), 'XDG_DATA_DIRS': '/nonexistent', 'HOME': self.home.name})
        self.env.start()
        thumbs._icon_cache.clear()

    def tearDown(self):
        self.env.stop()
        thumbs._icon_cache.clear()
        self.home.cleanup()

    def test_exact_generic_and_fallback_theme(self):
        self.assertTrue(thumbs.icon_file('/x/a.pdf').endswith('Nirvana/mimetypes/96/application-pdf.png'))
        # No exact xlsx icon: the office generic is used.
        self.assertTrue(thumbs.icon_file('/x/a.xlsx').endswith('x-office-spreadsheet.png'))
        # Only Nirvana-Fallback has it.
        self.assertTrue(thumbs.icon_file('/x/a.flac').endswith('Nirvana-Fallback/mimetypes/64/audio-x-generic.png'))
        # Nothing at all: '' keeps the Material glyph in the UI.
        self.assertEqual(thumbs.icon_file('/x/a.zip'), '')

    def test_folders_use_special_names_first(self):
        self.assertTrue(thumbs.icon_file('/x/Downloads', True).endswith('folder-downloads.png'))
        self.assertTrue(thumbs.icon_file('/x/Descargas', True).endswith('folder-downloads.png'))
        self.assertTrue(thumbs.icon_file('/x/Projects', True).endswith('places/96/folder.png'))

    def test_markdown_names(self):
        names = thumbs.icon_names('/x/notes.md')
        self.assertEqual(names[:2], ['text-markdown', 'text-x-markdown'])


class PreviewTests(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.root = Path(self.dir.name)
        self.cache_env = mock.patch.dict(os.environ, {'XDG_CACHE_HOME': str(self.root / 'xdg-cache')})
        self.cache_env.start()
        self.thumbs = thumbs.Thumbnails(self.root / 'cache')

    def tearDown(self):
        self.cache_env.stop()
        self.dir.cleanup()

    def test_text_files_return_their_first_lines(self):
        note = self.root / 'note.md'
        note.write_text('# Title\n' + 'x' * 2000)
        result = self.thumbs.make(note)
        self.assertTrue(result['text'].startswith('# Title'))
        self.assertLessEqual(len(result['text']), 900)

    def test_freedesktop_thumbnails_are_reused(self):
        doc = self.root / 'report.docx'
        doc.write_bytes(b'doc')
        import hashlib
        digest = hashlib.md5(thumbs.file_uri(doc).encode()).hexdigest()
        cached = self.root / 'xdg-cache/thumbnails/large' / (digest + '.png')
        cached.parent.mkdir(parents=True)
        cached.write_bytes(b'png')
        self.assertEqual(self.thumbs.cached(doc), {'thumb': cached.as_uri()})

    @unittest.skipUnless(FFMPEG, 'ffmpeg unavailable')
    def test_video_frame_audio_cover_and_remembered_misses(self):
        video, cover, plain, art = (self.root / n for n in ('clip.mp4', 'song.mp3', 'plain.mp3', 'art.png'))
        run = lambda *a: subprocess.run([FFMPEG, '-nostdin', '-loglevel', 'error', *a], check=True, timeout=30)
        run('-f', 'lavfi', '-i', 'testsrc=size=64x48:duration=1', '-pix_fmt', 'yuv420p', str(video))
        run('-f', 'lavfi', '-i', 'color=red:size=32x32', '-frames:v', '1', str(art))
        run('-f', 'lavfi', '-i', 'sine=duration=1', str(plain))
        run('-i', str(plain), '-i', str(art), '-map', '0:a', '-map', '1:v', '-c:a', 'copy', '-c:v', 'png',
            '-disposition:v', 'attached_pic', str(cover))
        self.assertIn('thumb', self.thumbs.make(video))
        self.assertIn('thumb', self.thumbs.make(cover))
        self.assertEqual(self.thumbs.make(plain), {})
        # The miss is remembered, and a cached preview needs no work.
        self.assertEqual(self.thumbs.cached(plain), {})
        self.assertIn('thumb', self.thumbs.cached(video))

    @unittest.skipUnless(shutil.which('pdftoppm'), 'pdftoppm unavailable')
    def test_pdf_first_page(self):
        pdf = self.root / 'page.pdf'
        body = b'%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n' \
               b'3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 300]>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n'
        pdf.write_bytes(body)
        result = self.thumbs.make(pdf)
        self.assertIn('thumb', result)
        self.assertTrue(Path(result['thumb'][7:]).exists())

    def test_wants_preview(self):
        self.assertTrue(thumbs.wants_preview('/x/a.pdf'))
        self.assertTrue(thumbs.wants_preview('/x/a.MP4'))
        self.assertTrue(thumbs.wants_preview('/x/a.ogg'))
        self.assertTrue(thumbs.wants_preview('/x/a.md'))
        self.assertFalse(thumbs.wants_preview('/x/a.zip'))


class EngineIconTests(unittest.TestCase):
    def test_every_engine_has_a_flat_svg_logo(self):
        import json
        import re
        engines = json.loads((ROOT / 'assets/WebSearchEngines.json').read_text())
        for engine in engines:
            self.assertRegex(engine.get('icon', ''), r'^[a-z0-9-]+\.svg$', engine['id'])
            for key in ('icon', 'iconOnDark'):
                if key not in engine:
                    continue
                svg = (ROOT / 'assets/engine-icons' / engine[key]).read_text()
                self.assertTrue(svg.lstrip().startswith('<svg'), engine['id'])
                # Shapes only: nothing that could load or run anything.
                self.assertIsNone(re.search(r'<script|<image|foreignObject|href=|on[a-z]+=', svg, re.I), engine['id'])
                # Every logo carries its own colour (brand, or a light ink for dark themes).
                self.assertRegex(svg, r'(fill|stroke)="#[0-9A-Fa-f]{6}"', engine['id'])

    def test_web_menu_receives_the_logo_path(self):
        spec = importlib.util.spec_from_file_location('web_search', ROOT / 'scripts/web-search.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        self.assertTrue(module.engine_icon({'icon': 'google.svg'}).endswith('assets/engine-icons/google.svg'))
        self.assertEqual(module.engine_icon({'icon': '../secret.svg'}), '')
        self.assertEqual(module.engine_icon({}), '')


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
class VisualTests(unittest.TestCase):
    def test_priority_of_pictures(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'core').mkdir()
            (root / 'panels').mkdir()
            shutil.copyfile(ROOT / 'panels/SearchFileIcon.qml', root / 'panels/SearchFileIcon.qml')
            stubs = {
                'Theme': 'property color accent:"#36f";function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a)}',
                'Appearance': 'property bool light:false;property color hairline:"#444"',
            }
            for name, body in stubs.items():
                (root / 'core' / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in stubs))
            (root / 'tst_visual.qml').write_text('''import QtQuick
import QtTest
import "panels"
TestCase {
 name:"SearchFileIcon";when:windowShown;visible:true;width:200;height:120
 function init(){v.thumbs={};v.item={source:"file",kind:"documents",path:"/x/a.pdf",icon:"description"}}
 SearchFileIcon{id:v;width:110;height:72;item:({source:"file",kind:"documents",path:"/x/a.pdf",icon:"description"})}
 function test_priority(){
  compare(v.shown,"glyph");
  v.item={source:"file",kind:"documents",path:"/x/a.pdf",icon:"description",iconFile:"/i/pdf.png"};compare(v.shown,"icon");
  v.thumbs={"/x/a.pdf":{thumb:"",text:"# notes"}};compare(v.shown,"text");
  v.thumbs={"/x/a.pdf":{thumb:"file:///t/a.png",text:""}};compare(v.shown,"preview");
  v.item={source:"file",kind:"images",path:"/x/b.png",uri:"file:///x/b.png"};compare(v.shown,"image");
  v.thumbs={};v.item={source:"clipboard",text:"copied",icon:"content_paste"};compare(v.shown,"glyph");
  // Engine logos are drawn at glyph size, not filling the slot.
  v.item={source:"engine",icon:"language",logo:true,iconFile:"/i/g.svg"};compare(v.shown,"icon");
  compare(findChild(v,"search-file-type-icon").width,v.glyphSize*.85);
 }
 function test_missing_icon_file_falls_back_to_glyph(){
  v.thumbs={};v.item={source:"file",kind:"documents",path:"/x/c.zip",icon:"description",iconFile:"/nonexistent/zip.png"};
  tryVerify(()=>findChild(v,"search-file-glyph").visible,2000);
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_visual.qml')], capture_output=True, text=True,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
