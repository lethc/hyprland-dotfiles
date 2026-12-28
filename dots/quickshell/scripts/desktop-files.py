#!/usr/bin/env python3
"""Desktop folder worker: one JSON object per line on stdin/stdout.

Lists the XDG desktop directory, watches it with inotify and performs file
operations requested by the desktop surface. File contents are never executed:
items are opened through GIO and .desktop launchers through `gio launch`.
"""
import ctypes
import hashlib
import json
import mimetypes
import os
from pathlib import Path
import queue
import select
import shutil
import struct
import subprocess
import sys
import threading
import time
from urllib.parse import quote, unquote, urlparse

try:
    import gi
    gi.require_version('Gio', '2.0')
    from gi.repository import Gio
except (ImportError, ValueError):
    Gio = None

HOME = Path.home()
CACHE = Path(os.environ.get('XDG_CACHE_HOME', str(HOME / '.cache')))
DEFAULTS = {
    'terminal': ['foot'],
    'fileManager': ['dolphin', '--select'],
    'displaySettings': ['nwg-displays'],
}
RASTER = {'png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp', 'svg', 'avif', 'ico', 'tif', 'tiff', 'heic'}
DOCUMENT_TYPES = (
    'application/pdf', 'application/msword', 'application/rtf', 'application/epub',
    'application/vnd.openxmlformats', 'application/vnd.oasis.opendocument',
    'application/vnd.ms-', 'application/x-tex', 'application/json', 'application/xml',
    'application/x-yaml', 'application/toml', 'application/x-shellscript',
)
APP_TYPES = ('application/x-desktop', 'application/x-executable', 'application/x-appimage',
             'application/vnd.appimage', 'application/x-msdownload')
MAX_NAME = 255
# Side of the previews made here: sharp for the largest icons on a scaled monitor.
THUMB_SIZE = 512
# Qt draws these from the file itself, at any size.
SELF_DRAWN = {'svg', 'ico'}


def user_directory(key, fallback):
    try:
        value = subprocess.run(['xdg-user-dir', key], capture_output=True, text=True,
                               timeout=2, check=True).stdout.strip()
        path = Path(value).expanduser()
        # An unset XDG directory resolves to $HOME; never show the whole home.
        if value and path.is_absolute() and path != HOME:
            return path
    except (OSError, subprocess.SubprocessError):
        pass
    return HOME / fallback


def file_uri(path):
    return 'file://' + quote(str(path))


def valid_name(name):
    return (isinstance(name, str) and name not in ('', '.', '..') and '/' not in name
            and '\0' not in name and len(name.encode('utf-8', 'surrogateescape')) <= MAX_NAME)


def unique_path(directory, name):
    """Return directory/name, or 'stem (2).ext', 'stem (3).ext'… when it exists."""
    candidate = directory / name
    if not os.path.lexists(candidate):
        return candidate
    path = Path(name)
    stem, suffix = (name, '') if name.startswith('.') or not path.suffix else (path.stem, path.suffix)
    if stem.endswith('.tar'):
        stem, suffix = stem[:-4], '.tar' + suffix
    number = 2
    while True:
        candidate = directory / f'{stem} ({number}){suffix}'
        if not os.path.lexists(candidate):
            return candidate
        number += 1


def desktop_entry(path):
    """Read Name/Icon from a launcher without executing anything."""
    values = {}
    language = (os.environ.get('LANG') or 'C').split('.')[0]
    short = language.split('_')[0]
    try:
        section = False
        for line in path.read_text(errors='replace').splitlines()[:400]:
            line = line.strip()
            if line.startswith('['):
                section = line == '[Desktop Entry]'
                continue
            if section and '=' in line and not line.startswith('#'):
                key, value = line.split('=', 1)
                values.setdefault(key.strip(), value.strip())
    except OSError:
        return '', ''
    name = values.get(f'Name[{language}]') or values.get(f'Name[{short}]') or values.get('Name', '')
    return name, values.get('Icon', '')


def classify(mime, is_dir, suffix):
    if is_dir:
        return 'folders'
    if suffix in ('desktop', 'appimage') or mime.startswith(APP_TYPES):
        return 'apps'
    if mime.startswith('image/'):
        return 'pictures'
    if mime.startswith('video/'):
        return 'videos'
    if mime.startswith('audio/'):
        return 'music'
    if mime.startswith('text/') or mime.startswith(DOCUMENT_TYPES) or suffix in ('md', 'org', 'rst', 'epub', 'pdf'):
        return 'documents'
    return 'others'


def content_type(path, is_dir):
    if is_dir:
        return 'inode/directory', ['folder']
    if Gio is not None:
        try:
            guessed, _ = Gio.content_type_guess(path.name, None)
            mime = Gio.content_type_get_mime_type(guessed) or guessed
            icon = Gio.content_type_get_icon(guessed)
            names = list(icon.get_names()) if hasattr(icon, 'get_names') else []
            generic = Gio.content_type_get_generic_icon_name(guessed)
            if generic and generic not in names:
                names.append(generic)
            return mime, names
        except Exception:
            pass
    mime = mimetypes.guess_type(path.name)[0] or 'application/octet-stream'
    major = mime.split('/')[0]
    generic = {'image': 'image-x-generic', 'video': 'video-x-generic', 'audio': 'audio-x-generic',
               'text': 'text-x-generic'}.get(major, 'application-x-generic')
    return mime, [mime.replace('/', '-'), generic]


def freedesktop_thumbnail(path, mtime, sizes=('x-large', 'large', 'xx-large', 'normal')):
    digest = hashlib.md5(file_uri(path).encode()).hexdigest()
    for size in sizes:
        candidate = CACHE / 'thumbnails' / size / (digest + '.png')
        try:
            if candidate.stat().st_mtime >= mtime:
                return candidate.as_uri()
        except OSError:
            continue
    return ''


def thumbnail_path(path, mtime, directory):
    """Where the rendered preview of this version of the file lives."""
    digest = hashlib.sha256(f'{path}\0{mtime}\0{THUMB_SIZE}'.encode()).hexdigest()
    return directory / (digest + '.png')


def thumbnail_commands(path, output):
    """Ways to draw the preview of a file, tried in order until one makes it."""
    suffix = path.suffix.lower().lstrip('.')
    if suffix == 'pdf':
        return [['pdftoppm', '-f', '1', '-singlefile', '-scale-to', str(THUMB_SIZE), '-png',
                 str(path), str(output.with_suffix(''))]]
    if suffix in RASTER:
        # Read from stdin: ImageMagick gives a meaning to some characters of a name.
        return [['magick', '-define', f'jpeg:size={THUMB_SIZE * 2}x{THUMB_SIZE * 2}', '-[0]', '-auto-orient',
                 '-thumbnail', f'{THUMB_SIZE}x{THUMB_SIZE}>', f'png:{output}']]
    fit = (f"scale='min({THUMB_SIZE},iw)':'min({THUMB_SIZE},ih)'"
           ':force_original_aspect_ratio=decrease:flags=lanczos')
    # A second in, past a black first frame; the start for shorter videos.
    return [['ffmpeg', '-nostdin', '-loglevel', 'error', '-ss', offset, '-i', str(path),
             '-frames:v', '1', '-vf', fit, '-y', str(output)] for offset in ('1', '0')]


def render_thumbnail(path, mtime, directory):
    """Render an image, video or PDF preview into the cache; return its URI or ''."""
    try:
        directory.mkdir(parents=True, exist_ok=True, mode=0o700)
        image = thumbnail_path(path, mtime, directory)
        if image.exists():
            return image.as_uri()
        # Renamed once complete, so an interrupted preview is never taken for a good one.
        partial = directory / f'{image.stem}.{os.getpid()}.part.png'
        try:
            for command in thumbnail_commands(path, partial):
                with open(path if command[0] == 'magick' else os.devnull, 'rb') as source:
                    done = subprocess.run(command, stdin=source, stdout=subprocess.DEVNULL,
                                          stderr=subprocess.DEVNULL, timeout=8)
                if done.returncode == 0 and partial.exists() and partial.stat().st_size:
                    partial.replace(image)
                    return image.as_uri()
        finally:
            partial.unlink(missing_ok=True)
        return ''
    except (OSError, subprocess.SubprocessError):
        return ''


def prune_thumbnails(directory):
    # Bound disposable cache growth; source files are never touched.
    try:
        files = sorted(directory.glob('*.png'), key=lambda p: p.stat().st_mtime)
        for old in files[:-400]:
            old.unlink(missing_ok=True)
    except OSError:
        pass


class Worker:
    def __init__(self, config):
        self.config = {**DEFAULTS, **{k: v for k, v in config.items() if k in DEFAULTS}}
        self.desktop = user_directory('DESKTOP', 'Desktop')
        self.templates = user_directory('TEMPLATES', 'Templates')
        self.desktop.mkdir(parents=True, exist_ok=True)
        self.thumb_dir = CACHE / 'quickshell' / 'desktop-thumbs'
        self.thumbs = {}
        self.pending_thumbs = queue.Queue()
        self.queued = set()
        self.cut = []
        self.lock = threading.Lock()
        self.output = threading.Lock()
        self.last = None
        self.stop = threading.Event()

    # ---------------------------------------------------------------- output
    def emit(self, kind, **data):
        with self.output:
            try:
                print(json.dumps(dict(type=kind, **data), ensure_ascii=False), flush=True)
            except (BrokenPipeError, OSError):
                self.stop.set()

    def error(self, message):
        self.emit('error', message=str(message))

    # --------------------------------------------------------------- listing
    def describe(self, entry):
        path = Path(entry.path)
        link = entry.is_symlink()
        try:
            st = entry.stat()
            broken = False
        except OSError:
            st = entry.stat(follow_symlinks=False)
            broken = True
        is_dir = not broken and entry.is_dir()
        suffix = path.suffix.lower().lstrip('.')
        mime, icons = content_type(path, is_dir)
        label = entry.name
        if suffix == 'desktop' and not is_dir:
            name, icon = desktop_entry(path)
            label = name or path.stem
            if icon:
                icons = [icon] + icons
        kind = classify(mime, is_dir, suffix)
        image = kind == 'pictures' and suffix in RASTER and not broken
        thumb = ''
        if not broken and not is_dir and kind in ('pictures', 'videos', 'documents'):
            thumb = (self.thumbs.get((entry.path, st.st_mtime_ns))
                     or freedesktop_thumbnail(path, st.st_mtime, ('x-large', 'large', 'xx-large')))
            drawable = kind == 'videos' or suffix == 'pdf' or image and suffix not in SELF_DRAWN
            if not thumb and drawable:
                # The 128 px copy that file managers leave is blurry: show it only meanwhile.
                thumb = freedesktop_thumbnail(path, st.st_mtime, ('normal',))
                self.queue_thumbnail(path, st)
        created = getattr(st, 'st_birthtime', 0) or st.st_ctime
        return dict(name=entry.name, path=entry.path, uri=file_uri(entry.path), label=label, dir=is_dir, link=link, broken=broken,
                    writable=os.access(entry.path, os.W_OK, follow_symlinks=not broken), mime=mime, kind=kind,
                    icons=icons, image=image, thumb=thumb, size=0 if is_dir else st.st_size,
                    mtime=st.st_mtime, ctime=created)

    def listing(self):
        items = []
        try:
            with os.scandir(self.desktop) as entries:
                for entry in entries:
                    if entry.name.startswith('.'):
                        continue
                    try:
                        items.append(self.describe(entry))
                    except OSError:
                        continue
        except OSError as error:
            self.error(error)
        return items

    def publish(self, force=False):
        items = self.listing()
        encoded = json.dumps(items, sort_keys=True)
        if force or encoded != self.last:
            self.last = encoded
            self.emit('items', directory=str(self.desktop), items=items)

    # ------------------------------------------------------------ thumbnails
    def queue_thumbnail(self, path, st):
        key = (str(path), st.st_mtime_ns)
        if key in self.queued:
            return
        self.queued.add(key)
        self.pending_thumbs.put((path, st.st_mtime_ns))

    def thumbnail_loop(self):
        while not self.stop.is_set():
            try:
                path, mtime = self.pending_thumbs.get(timeout=.5)
            except queue.Empty:
                continue
            thumb = render_thumbnail(path, mtime, self.thumb_dir)
            if thumb:
                self.thumbs[(str(path), mtime)] = thumb
                self.emit('thumb', path=str(path), thumb=thumb)
            prune_thumbnails(self.thumb_dir)

    # ---------------------------------------------------------------- watch
    def watch_loop(self):
        lib = ctypes.CDLL(None, use_errno=True)
        fd = lib.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
        if fd < 0:
            while not self.stop.wait(2):
                self.publish()
            return
        # create, delete, moved from/to, close-write, attrib, delete/move self
        mask = 0x100 | 0x200 | 0x40 | 0x80 | 0x8 | 0x4 | 0x400 | 0x800
        lib.inotify_add_watch(fd, os.fsencode(str(self.desktop)), mask)
        changed = 0.0
        try:
            while not self.stop.is_set():
                if select.select([fd], [], [], .25)[0]:
                    raw = os.read(fd, 65536)
                    pos = 0
                    while pos + 16 <= len(raw):
                        _, event, _, length = struct.unpack_from('iIII', raw, pos)
                        pos += 16 + length
                        if event & (0x400 | 0x800):
                            # The directory itself moved or vanished: recreate and rewatch.
                            self.desktop.mkdir(parents=True, exist_ok=True)
                            lib.inotify_add_watch(fd, os.fsencode(str(self.desktop)), mask)
                    changed = time.monotonic()
                if changed and time.monotonic() - changed > .12:
                    changed = 0.0
                    self.publish()
        finally:
            os.close(fd)

    # ------------------------------------------------------------ validation
    def inside(self, value, allow_desktop=False):
        """A direct child of the desktop (or the desktop itself), not resolved through links."""
        if not isinstance(value, str) or not value.startswith('/'):
            raise ValueError('Ruta inválida')
        path = Path(os.path.normpath(value))
        if allow_desktop and path == self.desktop:
            return path
        if Path(os.path.realpath(path.parent)) != Path(os.path.realpath(self.desktop)) or not os.path.lexists(path):
            raise ValueError('El elemento ya no está en el escritorio')
        return path

    def paths(self, request):
        values = request.get('paths')
        if not isinstance(values, list) or not values:
            raise ValueError('No hay elementos seleccionados')
        return [self.inside(v) for v in values[:5000]]

    # ------------------------------------------------------------- commands
    def launch(self, args, cwd=None):
        subprocess.Popen(args, cwd=cwd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)

    def command(self, name):
        value = self.config.get(name)
        if isinstance(value, str):
            value = [value]
        if not isinstance(value, list) or not value or not all(isinstance(v, str) and v for v in value):
            raise ValueError('Comando inválido en config/desktop.json: ' + name)
        return value

    def do_open(self, request):
        for path in self.paths(request):
            if path.suffix.lower() == '.desktop' and path.is_file():
                self.launch(['gio', 'launch', str(path)], cwd=str(self.desktop))
            else:
                self.launch(['gio', 'open', str(path)])

    def do_trash(self, request):
        paths = self.paths(request)
        result = subprocess.run(['gio', 'trash', '--', *map(str, paths)], capture_output=True, text=True, timeout=30)
        if result.returncode:
            raise ValueError(result.stderr.strip() or 'No se pudo mover a la papelera')
        self.publish()

    def do_rename(self, request):
        path = self.inside(request.get('path'))
        name = str(request.get('name', '')).strip()
        if not valid_name(name):
            raise ValueError('Nombre no válido')
        if name == path.name:
            return
        target = self.desktop / name
        if os.path.lexists(target) and name.casefold() != path.name.casefold():
            raise ValueError('Ya existe un elemento con ese nombre')
        os.rename(path, target)
        self.emit('renamed', **{'from': path.name, 'to': name})
        self.publish()

    def do_new_folder(self, request):
        name = str(request.get('name') or 'Nueva carpeta')
        if not valid_name(name):
            raise ValueError('Nombre no válido')
        target = unique_path(self.desktop, name)
        target.mkdir()
        self.emit('created', name=target.name, rename=True, cell=request.get('cell'))
        self.publish()

    def template_list(self):
        result = []
        try:
            for path in sorted(self.templates.iterdir(), key=lambda p: p.name.casefold()):
                if path.name.startswith('.') or not path.is_file():
                    continue
                label = path.stem
                if path.suffix.lower() == '.desktop':
                    continue
                mime, icons = content_type(path, False)
                result.append(dict(name=path.name, label=label, path=str(path), icons=icons))
        except OSError:
            pass
        return result[:40]

    def do_new_file(self, request):
        template = request.get('template')
        if template:
            source = Path(os.path.normpath(str(template)))
            if Path(os.path.realpath(source.parent)) != Path(os.path.realpath(self.templates)) or not source.is_file():
                raise ValueError('Plantilla no válida')
            target = unique_path(self.desktop, source.name)
            shutil.copyfile(source, target)
        else:
            name = str(request.get('name') or 'Nuevo documento.txt')
            if not valid_name(name):
                raise ValueError('Nombre no válido')
            target = unique_path(self.desktop, name)
            with open(target, 'x'):
                pass
        self.emit('created', name=target.name, rename=True, cell=request.get('cell'))
        self.publish()

    def do_move(self, request):
        paths = self.paths(request)
        target = self.inside(request.get('target'), allow_desktop=True)
        if not target.is_dir():
            raise ValueError('El destino no es una carpeta')
        real_target = os.path.realpath(target)
        for path in paths:
            if os.path.realpath(path) == real_target or real_target.startswith(os.path.realpath(path) + os.sep):
                continue
            shutil.move(str(path), str(unique_path(target, path.name)))
        self.publish()

    def clipboard_types(self):
        try:
            result = subprocess.run(['wl-paste', '--list-types'], capture_output=True, text=True, timeout=1.5)
            return result.stdout.split() if result.returncode == 0 else []
        except (OSError, subprocess.SubprocessError):
            return []

    def do_clipboard(self, request):
        types = self.clipboard_types()
        self.emit('clipboard', files='text/uri-list' in types, image='image/png' in types)

    def do_copy(self, request, cut=False):
        paths = self.paths(request)
        payload = '\r\n'.join(file_uri(p) for p in paths) + '\r\n'
        subprocess.run(['wl-copy', '--type', 'text/uri-list'], input=payload.encode(), check=True, timeout=3)
        self.cut = [str(p) for p in paths] if cut else []
        self.emit('clipboard', files=True, image=False, cut=self.cut)

    def do_copy_path(self, request):
        text = '\n'.join(str(p) for p in self.paths(request))
        subprocess.run(['wl-copy', '--'], input=text.encode(), check=True, timeout=3)

    def do_paste(self, request):
        types = self.clipboard_types()
        created = []
        if 'text/uri-list' in types:
            raw = subprocess.run(['wl-paste', '--no-newline', '--type', 'text/uri-list'],
                                 capture_output=True, timeout=5).stdout.decode('utf-8', 'replace')
            sources = []
            for line in raw.splitlines():
                line = line.strip()
                if not line or line.startswith('#'):
                    continue
                parsed = urlparse(line)
                if parsed.scheme == 'file' and parsed.netloc in ('', 'localhost'):
                    path = Path(unquote(parsed.path))
                    if path.is_absolute() and os.path.lexists(path):
                        sources.append(path)
            move = bool(self.cut) and sorted(map(str, sources)) == sorted(self.cut)
            for source in sources[:5000]:
                if move and source.parent == self.desktop:
                    continue
                target = unique_path(self.desktop, source.name)
                if move:
                    shutil.move(str(source), str(target))
                elif source.is_dir() and not source.is_symlink():
                    shutil.copytree(source, target, symlinks=True)
                else:
                    shutil.copy2(source, target, follow_symlinks=False)
                created.append(target.name)
            if move:
                self.cut = []
        elif 'image/png' in types:
            target = unique_path(self.desktop, str(request.get('imageName') or 'Imagen pegada.png'))
            data = subprocess.run(['wl-paste', '--type', 'image/png'], capture_output=True, timeout=5).stdout
            if data:
                target.write_bytes(data)
                created.append(target.name)
        if created:
            self.emit('pasted', names=created, cell=request.get('cell'))
        self.publish()

    def do_terminal(self, request):
        path = request.get('path') or str(self.desktop)
        directory = self.inside(path, allow_desktop=True)
        if not directory.is_dir():
            directory = directory.parent
        self.launch(self.command('terminal'), cwd=str(directory))

    def do_reveal(self, request):
        path = self.inside(request.get('path'))
        self.launch(self.command('fileManager') + [str(path)])

    def do_display_settings(self, request):
        self.launch(self.command('displaySettings'))

    def do_templates(self, request):
        self.emit('templates', items=self.template_list())

    def do_refresh(self, request):
        self.thumbs.clear()
        self.queued.clear()
        self.publish(force=True)

    # ----------------------------------------------------------------- main
    def handle(self, request):
        action = request.get('action')
        handlers = {
            'open': self.do_open, 'trash': self.do_trash, 'rename': self.do_rename,
            'newFolder': self.do_new_folder, 'newFile': self.do_new_file, 'move': self.do_move,
            'copy': self.do_copy, 'cut': lambda r: self.do_copy(r, True), 'copyPath': self.do_copy_path,
            'paste': self.do_paste, 'clipboard': self.do_clipboard, 'terminal': self.do_terminal,
            'reveal': self.do_reveal, 'displaySettings': self.do_display_settings,
            'templates': self.do_templates, 'refresh': self.do_refresh,
        }
        handler = handlers.get(action)
        if not handler:
            return
        for key in ('LANG', 'LANGUAGE', 'LC_ALL', 'LC_MESSAGES'):
            value = (request.get('environment') or {}).get(key)
            if isinstance(value, str):
                os.environ[key] = value
        try:
            handler(request)
        except (OSError, ValueError, subprocess.SubprocessError, shutil.Error) as error:
            self.error(error)

    def run(self):
        for target in (self.watch_loop, self.thumbnail_loop):
            threading.Thread(target=target, daemon=True).start()
        self.emit('ready', directory=str(self.desktop), templates=self.template_list())
        self.publish(force=True)
        for line in sys.stdin:
            if len(line) > 1_000_000:
                continue
            try:
                request = json.loads(line)
            except ValueError:
                continue
            if isinstance(request, dict):
                self.handle(request)
        self.stop.set()


def main():
    # Files created on the desktop keep the session's normal umask.
    config_path = Path(__file__).resolve().parents[1] / 'config' / 'desktop.json'
    try:
        config = json.loads(config_path.read_text())
        if not isinstance(config, dict):
            config = {}
    except (OSError, ValueError):
        config = {}
    Worker(config).run()


if __name__ == '__main__':
    main()
