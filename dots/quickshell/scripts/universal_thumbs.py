"""File-type icons and small previews for universal search results.

Icons come from the Nirvana icon theme whatever the active theme is; when
Nirvana lacks one, the result keeps its Material glyph. Previews reuse the
freedesktop thumbnail cache that file managers fill, and otherwise are made
here: the first PDF page, a video frame, an audio file's embedded cover, or
the first lines of a Markdown/text file. Source files are only read.
"""
import hashlib
import mimetypes
import os
from pathlib import Path
import subprocess
from urllib.parse import quote

THEMES = ('Nirvana', 'Nirvana-Fallback')
CATEGORIES = ('mimetypes', 'places', 'apps', 'status', 'devices')
SIZES = ('96', '128', '64', '256', '48', '512', '32', 'scalable')
EXTENSIONS = ('.png', '.svg')
TEXT_PREVIEW = set('md markdown txt org rst'.split())
OFFICE = (
    ('wordprocessing', 'x-office-document'), ('msword', 'x-office-document'), ('opendocument.text', 'x-office-document'),
    ('rtf', 'x-office-document'), ('spreadsheet', 'x-office-spreadsheet'), ('ms-excel', 'x-office-spreadsheet'),
    ('csv', 'x-office-spreadsheet'), ('presentation', 'x-office-presentation'), ('powerpoint', 'x-office-presentation'),
)
# Well-known home folders get their own Nirvana folder icon.
FOLDERS = {
    'desktop': 'folder-desktop', 'escritorio': 'folder-desktop', 'documents': 'folder-documents', 'documentos': 'folder-documents',
    'downloads': 'folder-downloads', 'descargas': 'folder-downloads', 'music': 'folder-music', 'música': 'folder-music',
    'pictures': 'folder-pictures', 'imágenes': 'folder-pictures', 'videos': 'folder-videos', 'vídeos': 'folder-videos',
    'templates': 'folder-templates', 'plantillas': 'folder-templates', 'public': 'folder-publicshare', 'público': 'folder-publicshare',
    }
_mimetypes_ready = False
_icon_cache = {}


def theme_roots():
    homes = [os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share')]
    homes += (os.environ.get('XDG_DATA_DIRS') or '/usr/local/share:/usr/share').split(':')
    roots = [Path(os.path.expanduser('~/.icons'))] + [Path(home) / 'icons' for home in homes if home]
    return [root / theme for theme in THEMES for root in roots if (root / theme).is_dir()]


def find_icon(names):
    """The first of `names` found in Nirvana, as a file path ('' if none)."""
    key = tuple(names)
    if key in _icon_cache:
        return _icon_cache[key]
    found = ''
    roots = theme_roots()
    for name in names:
        for root in roots:
            for category in CATEGORIES:
                for size in SIZES:
                    for extension in EXTENSIONS:
                        candidate = root / category / size / (name + extension)
                        if candidate.is_file():
                            found = str(candidate)
                            break
                    if found: break
                if found: break
            if found: break
        if found: break
    _icon_cache[key] = found
    return found


def mime_type(path):
    global _mimetypes_ready
    if not _mimetypes_ready:
        mimetypes.add_type('text/markdown', '.md')
        mimetypes.add_type('text/markdown', '.markdown')
        _mimetypes_ready = True
    return mimetypes.guess_type(str(path))[0] or ''


def icon_names(path, directory=False):
    path = Path(path)
    if directory:
        special = FOLDERS.get(path.name.lower())
        if str(path) == os.path.expanduser('~'):
            special = 'user-home'
        return ([special] if special else []) + ['folder', 'inode-directory']
    mime = mime_type(path)
    names = []
    if mime:
        names.append(mime.replace('/', '-'))
        if mime == 'text/markdown':
            names.append('text-x-markdown')
        for needle, generic in OFFICE:
            if needle in mime:
                names.append(generic)
                break
        major = mime.split('/')[0]
        if major in ('audio', 'video', 'image', 'text'):
            names.append(major + '-x-generic')
    names += ['application-x-generic', 'text-x-generic']
    return names


def icon_file(path, directory=False):
    return find_icon(icon_names(path, directory))


def file_uri(path):
    return 'file://' + quote(str(path))


def freedesktop_thumbnail(path, mtime):
    cache = Path(os.environ.get('XDG_CACHE_HOME') or os.path.expanduser('~/.cache')) / 'thumbnails'
    digest = hashlib.md5(file_uri(path).encode()).hexdigest()
    for size in ('large', 'x-large', 'normal'):
        candidate = cache / size / (digest + '.png')
        try:
            if candidate.stat().st_mtime >= mtime:
                return candidate.as_uri()
        except OSError:
            continue
    return ''


def wants_preview(path):
    suffix = Path(path).suffix.lower().lstrip('.')
    mime = mime_type(path)
    return suffix == 'pdf' or suffix in TEXT_PREVIEW or mime.startswith(('video/', 'audio/'))


class Thumbnails:
    def __init__(self, cache):
        self.dir = Path(cache) / 'search-thumbs'

    def key(self, path, st):
        return hashlib.sha256(f'{path}\0{st.st_mtime_ns}\0{st.st_size}'.encode()).hexdigest()

    def cached(self, path):
        """A preview that needs no work, or None when one must be made."""
        try:
            st = Path(path).stat()
        except OSError:
            return {}
        suffix = Path(path).suffix.lower().lstrip('.')
        if suffix in TEXT_PREVIEW:
            return None
        system = freedesktop_thumbnail(path, st.st_mtime)
        if system:
            return dict(thumb=system)
        key = self.key(path, st)
        image = self.dir / (key + '.png')
        if image.exists():
            return dict(thumb=image.as_uri())
        if (self.dir / (key + '.none')).exists():
            return {}
        return None

    def make(self, path):
        """Return {'thumb': uri} or {'text': first lines} or {} (nothing)."""
        path = Path(path)
        ready = self.cached(path)
        if ready is not None:
            return ready
        st = path.stat()
        suffix = path.suffix.lower().lstrip('.')
        if suffix in TEXT_PREVIEW:
            return dict(text=self.text(path, st))
        self.dir.mkdir(parents=True, exist_ok=True, mode=0o700)
        key = self.key(path, st)
        image = self.dir / (key + '.png')
        mime = mime_type(path)
        try:
            if suffix == 'pdf':
                command = ['pdftoppm', '-f', '1', '-l', '1', '-singlefile', '-scale-to', '320', '-png', str(path), str(image.with_suffix(''))]
                self.run(command)
            elif mime.startswith('video/'):
                for offset in ('3', '0'):
                    self.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-ss', offset, '-i', str(path), '-frames:v', '1',
                              '-vf', 'scale=320:-2', '-y', str(image)])
                    if image.exists():
                        break
            elif mime.startswith('audio/'):
                # Only the embedded cover (an attached picture stream).
                self.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-i', str(path), '-an', '-map', '0:v:0?',
                          '-frames:v', '1', '-vf', 'scale=320:-2', '-y', str(image)])
        except (OSError, subprocess.SubprocessError):
            pass
        if image.exists() and image.stat().st_size > 0:
            self.prune()
            return dict(thumb=image.as_uri())
        image.unlink(missing_ok=True)
        # Remember that this file has no preview, so it is not retried.
        (self.dir / (key + '.none')).touch()
        return {}

    @staticmethod
    def run(command):
        subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=8)

    @staticmethod
    def text(path, st):
        if st.st_size > 4_000_000:
            return ''
        try:
            with open(path, 'r', encoding='utf-8', errors='replace') as file:
                return file.read(900)
        except OSError:
            return ''

    def prune(self, keep=600):
        try:
            files = sorted(self.dir.iterdir(), key=lambda p: p.stat().st_mtime)
            for old in files[:-keep]:
                old.unlink(missing_ok=True)
        except OSError:
            pass
