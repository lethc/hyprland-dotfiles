#!/usr/bin/env python3
"""List the folder shown by the dock stack and open its items.

    dock-stack.py list FOLDER SORT
        Prints one JSON line with the folder's items, then one line for every
        video or PDF preview it had to render.
    dock-stack.py open FOLDER NAME
        Opens a direct child of that folder with its default application.
        Launchers are only revealed in the file manager, never executed.
"""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace('-', '_'), HERE / (name + '.py'))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


system = load('dock-system')
files = load('desktop-files')

# A fan, grid or list never needs more; the header still reports the real total.
LIMIT = 240
RENDERED = 30
# "added" is the change time: Linux records no arrival date, and moving or
# saving a file into the folder updates it.
SORTS = ('name', 'added', 'modified', 'created', 'kind')


def folder_path(folder):
    if folder != 'home' and folder not in system.USER_DIRS:
        raise ValueError('Carpeta del dock desconocida.')
    return Path(system.user_directory(folder))


def available_folders():
    """The choices worth offering: folders that exist on this account."""
    return [folder for folder in ('downloads', 'home', 'desktop', 'documents', 'pictures',
                                  'music', 'videos', 'templates', 'public')
            if folder_path(folder).is_dir()]


def birth_times(paths):
    """Creation times from coreutils, which reads them through statx."""
    if not paths:
        return []
    try:
        output = subprocess.run(['stat', '-c', '%W', '--'] + paths, capture_output=True,
                                text=True, timeout=5).stdout.split()
        if len(output) == len(paths):
            return [float(value) for value in output]
    except (OSError, ValueError, subprocess.SubprocessError):
        pass
    return [0.0] * len(paths)


def scan(directory):
    """(entry, stat, is_dir) for every visible child; broken links included."""
    found = []
    with os.scandir(directory) as entries:
        for entry in entries:
            if entry.name.startswith('.'):
                continue
            # Names that are not valid text cannot travel through JSON and argv.
            try:
                entry.name.encode('utf-8')
            except UnicodeEncodeError:
                continue
            try:
                try:
                    found.append((entry, entry.stat(), entry.is_dir()))
                except OSError:
                    found.append((entry, entry.stat(follow_symlinks=False), False))
            except OSError:
                continue
    return found


def ordered(found, sort):
    by_name = sorted(found, key=lambda item: (item[0].name.casefold(), item[0].name))
    if sort == 'name':
        return by_name
    if sort == 'kind':
        def kind(item):
            entry, _, is_dir = item
            suffix = Path(entry.name).suffix.lower().lstrip('.')
            mime = files.content_type(Path(entry.path), is_dir)[0]
            return (files.classify(mime, is_dir, suffix), mime)
        return sorted(by_name, key=kind)
    if sort == 'created':
        born = birth_times([entry.path for entry, _, _ in by_name])
        times = [value or item[1].st_mtime for value, item in zip(born, by_name)]
    else:
        times = [item[1].st_ctime if sort == 'added' else item[1].st_mtime for item in by_name]
    # Newest first; sorted() is stable, so ties keep the name order.
    return [item for _, item in sorted(zip(times, by_name), key=lambda pair: -pair[0])]


def describe(item, thumb_dir):
    entry, st, is_dir = item
    path = Path(entry.path)
    suffix = path.suffix.lower().lstrip('.')
    mime, icons = files.content_type(path, is_dir)
    kind = files.classify(mime, is_dir, suffix)
    thumb, render = '', False
    if not is_dir and kind in ('pictures', 'videos', 'documents'):
        thumb = files.freedesktop_thumbnail(path, st.st_mtime)
        if not thumb and (kind == 'videos' or suffix == 'pdf'):
            cached = files.thumbnail_path(path, st.st_mtime_ns, thumb_dir)
            thumb = cached.as_uri() if cached.exists() else ''
            render = not thumb
    image = kind == 'pictures' and suffix in files.RASTER and os.path.exists(path)
    result = dict(name=entry.name, dir=is_dir, icons=icons,
                  uri=files.file_uri(path) if image else '', thumb=thumb)
    return result, render, (path, st.st_mtime_ns)


def emit(kind, **data):
    print(json.dumps(dict(type=kind, **data), ensure_ascii=False), flush=True)


def listing(folder, sort):
    if sort not in SORTS:
        raise ValueError('Orden desconocido.')
    directory = folder_path(folder)
    thumb_dir = files.CACHE / 'quickshell' / 'desktop-thumbs'
    found = scan(directory)
    described = [describe(item, thumb_dir) for item in ordered(found, sort)[:LIMIT]]
    emit('items', folder=folder, sort=sort, directory=str(directory),
         directoryUri=files.file_uri(directory), total=len(found), folders=available_folders(),
         items=[result for result, _, _ in described])
    pending = [(result['name'], source) for result, render, source in described if render][:RENDERED]
    for name, (path, mtime) in pending:
        thumb = files.render_thumbnail(path, mtime, thumb_dir)
        if thumb:
            emit('thumb', folder=folder, name=name, thumb=thumb)
    if pending:
        files.prune_thumbnails(thumb_dir)


def open_item(folder, name):
    if not files.valid_name(name):
        raise ValueError('Nombre de archivo inválido.')
    directory = folder_path(folder)
    path = directory / name
    if not os.path.exists(path):
        raise ValueError('El archivo ya no está en la carpeta.')
    if path.suffix.lower() == '.desktop' and not path.is_dir():
        command = ['dolphin', '--select', str(path)]
    else:
        command = ['xdg-open', str(path)]
    subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


def main(argv):
    if len(argv) == 3 and argv[0] == 'list':
        listing(argv[1], argv[2])
    elif len(argv) == 3 and argv[0] == 'open':
        open_item(argv[1], argv[2])
    else:
        raise ValueError('Acción del dock desconocida.')


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError) as error:
        emit('error', message=str(error))
        sys.exit(1)
