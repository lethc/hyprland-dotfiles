#!/usr/bin/env python3
"""Takes, crops, copies and saves the screenshots of services/ScreenshotState.qml.

`freeze` copies every monitor to a private folder, so what is chosen afterwards is what was on
screen when the key was pressed. `finish` makes the picture of a choice, with its sound, and `read`
its text. Each one answers with a line of JSON. The folder lives in memory and goes with the job.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

RUNTIME = Path(os.environ.get('XDG_RUNTIME_DIR') or f'/run/user/{os.getuid()}') / 'hypr-screenshot'
SOUNDS = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config') / 'hypr/assets/sounds'
RESULTS = RUNTIME / 'results'
DAY = 24 * 3600


def run(*command, **options):
    return subprocess.run(command, check=True, timeout=20, stderr=subprocess.DEVNULL, **options)


def ask(what):
    return json.loads(run('hyprctl', '-j', *([what] if isinstance(what, str) else what), stdout=subprocess.PIPE).stdout)


def inside(path):
    """A file of ours, never any other that a job may name."""
    path = Path(path).resolve()
    if not path.is_relative_to(RUNTIME.resolve()):
        raise ValueError(f'{path} is not a screenshot')
    return path


def purge():
    """What a capture that never finished left behind, and the pictures that were only copied."""
    for path in [*RUNTIME.glob('shot-*'), *RESULTS.glob('*')]:
        try:
            if time.time() - path.stat().st_mtime > (600 if path.is_dir() else DAY):
                shutil.rmtree(path) if path.is_dir() else path.unlink()
        except OSError:
            pass


def windows(clients, monitors, rounding):
    """The windows on screen, from the lowest to the highest."""
    shown = {monitor[kind]['name'] for monitor in monitors for kind in ('activeWorkspace', 'specialWorkspace') if monitor[kind]['name']}
    seen = [(client['pinned'], client['workspace']['name'].startswith('special:'), bool(client['fullscreen']), client['floating'], place, client)
            for place, client in enumerate(clients)
            if client['mapped'] and not client['hidden'] and client.get('visible', True) and (client['pinned'] or client['workspace']['name'] in shown)]
    seen.sort(key=lambda entry: entry[:5])
    return [{'id': client['stableId'], 'title': client['title'], 'class': client['class'],
             'x': client['at'][0], 'y': client['at'][1], 'width': client['size'][0], 'height': client['size'][1],
             'rounding': 0 if client['fullscreen'] else rounding}
            for *_, client in seen]


def freeze(_):
    RESULTS.mkdir(mode=0o700, parents=True, exist_ok=True)
    RUNTIME.chmod(0o700)
    purge()
    folder = RUNTIME / f'shot-{time.time_ns()}'
    folder.mkdir(mode=0o700)
    with ThreadPoolExecutor() as pool:
        clients = pool.submit(ask, 'clients')
        rounding = pool.submit(ask, ('getoption', 'decoration:rounding'))
        pointer = pool.submit(ask, 'cursorpos')
        monitors = ask('monitors')

        def copy(name):
            file = folder / f'{name}.ppm'
            # No compression: it is read again at once.
            run('grim', '-t', 'ppm', '-o', name, str(file))
            return name, str(file)
        outputs = dict(pool.map(copy, [monitor['name'] for monitor in monitors]))
        focused = next((monitor['name'] for monitor in monitors if monitor['focused']), '')
        return {'folder': str(folder), 'outputs': outputs, 'focused': focused, 'pointer': pointer.result(),
                'windows': windows(clients.result(), monitors, rounding.result().get('int', 0))}


def window_image(folder, window):
    """A window on its own, even where others cover it, with the corners that the desktop cuts."""
    from PIL import Image, ImageChops, ImageDraw
    path = inside(folder) / f'window-{int(window["id"], 16):x}.png'
    if not path.exists():
        run('grim', '-l', '0', '-T', window['id'], str(path))
        image = Image.open(path).convert('RGBA')
        radius = window.get('rounding', 0) * image.width / window['width']
        if radius >= 1:
            # Drawn larger and reduced, for a smooth edge.
            corners = Image.new('L', (image.width * 4, image.height * 4), 0)
            ImageDraw.Draw(corners).rounded_rectangle((0, 0, corners.width - 1, corners.height - 1), radius * 4, fill=255)
            image.putalpha(ImageChops.multiply(image.getchannel('A'), corners.resize(image.size, Image.Resampling.BOX)))
        image.save(path, 'PNG', compress_level=0)
    return path


def window(options):
    from PIL import Image
    job = json.loads(options.job)
    path = window_image(job['folder'], job['window'])
    with Image.open(path) as image:
        return {'file': str(path), 'width': image.width, 'height': image.height}


def picture(job):
    """The chosen image: the strips that the editor drew, a window or a piece of a monitor."""
    from PIL import Image
    if job.get('strips'):
        strips = [Image.open(inside(strip['file'])).crop((0, 0, strip['width'], strip['height'])) for strip in job['strips']]
        if len(strips) == 1:
            return strips[0]
        whole = Image.new(strips[0].mode, (strips[0].width, sum(strip.height for strip in strips)))
        top = 0
        for strip in strips:
            whole.paste(strip, (0, top))
            top += strip.height
        return whole
    back = job.get('background') or 'transparent'
    if job.get('window') and back != 'real':
        image = Image.open(window_image(job['folder'], job['window']))
        return image if back == 'transparent' else Image.alpha_composite(Image.new('RGBA', image.size, back), image).convert('RGB')
    screen = Image.open(inside(job['screen']))
    left, top, width, height = job.get('box') or (0, 0, *screen.size)
    return screen.crop((max(0, left), max(0, top), min(screen.width, left + width), min(screen.height, top + height)))


def folder():
    try:
        pictures = subprocess.run(['xdg-user-dir', 'PICTURES'], capture_output=True, text=True).stdout.strip()
    except OSError:
        pictures = ''
    # Without a folder of its own, xdg-user-dir answers with the home.
    if not pictures or Path(pictures) == Path.home():
        pictures = Path.home() / 'Pictures'
    return Path(pictures) / 'Screenshots'


def free(directory):
    """A name of this moment that nothing has yet."""
    directory.mkdir(parents=True, exist_ok=True)
    stamp = time.strftime('%Y-%m-%d_%H-%M-%S')
    names = (f'{stamp}{"" if not number else f"_{number}"}.png' for number in range(1000))
    return next(directory / name for name in names if not (directory / name).exists())


def play(name):
    try:
        subprocess.Popen(['paplay', str(SOUNDS / name)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError:
        pass


def copy_image(path):
    # wl-copy stays behind holding the picture: with our output it would keep the shell waiting.
    with open(path, 'rb') as source:
        run('wl-copy', '-t', 'image/png', stdin=source, stdout=subprocess.DEVNULL)


def discard(job):
    if job.get('folder'):
        shutil.rmtree(inside(job['folder']), ignore_errors=True)


def finish(options):
    job = json.loads(options.job)
    image = picture(job)
    path = free(folder() if job.get('save') else RESULTS)
    draft = path.with_name(f'.{path.name}.part')
    # Level 1 takes a third of the time of the default for a few more bytes.
    image.save(draft, 'PNG', compress_level=1 if image.width * image.height > 4_000_000 or not job.get('save') else 6)
    draft.replace(path)
    play('Grab.aif')
    if job.get('copy'):
        copy_image(path)
    discard(job)
    return {'file': str(path), 'saved': bool(job.get('save')), 'copied': bool(job.get('copy')), 'width': image.width, 'height': image.height}


def read(options):
    """The text of the choice, to the clipboard."""
    job = json.loads(options.job)
    image = picture(job).convert('RGB')
    # Tesseract misses the small print of a screen: it was trained on 300 dpi pages.
    if image.width * image.height < 6_000_000:
        image = image.resize((image.width * 2, image.height * 2))
    source = Path(job['folder']) / 'text.png'
    image.save(inside(source), 'PNG', compress_level=1)
    text = run('tesseract', '-l', job.get('language') or 'eng', str(source), '-', stdout=subprocess.PIPE, text=True).stdout.strip()
    discard(job)
    if text:
        run('wl-copy', input=text, text=True, stdout=subprocess.DEVNULL)
        play('Screen_Capture.aif')
    return {'text': text}


def tiles(image, folder):
    """A picture in pieces that fit in a texture of the graphics card."""
    pieces = []
    for top in range(0, image.height, 4096):
        file = folder / f'tile-{top}.{"png" if image.mode == "RGBA" else "ppm"}'
        piece = image.crop((0, top, image.width, min(image.height, top + 4096)))
        piece.save(file, **({'compress_level': 0} if image.mode == 'RGBA' else {}))
        pieces.append({'file': str(file), 'top': top, 'height': piece.height})
    return {'folder': str(folder), 'width': image.width, 'height': image.height, 'tiles': pieces}


def open_file(options):
    """A picture that was already made, for the editor."""
    from PIL import Image
    folder = RUNTIME / f'shot-{time.time_ns()}'
    folder.mkdir(mode=0o700, parents=True)
    with Image.open(options.file) as image:
        return tiles(image if image.mode in ('RGB', 'RGBA') else image.convert('RGBA'), folder)


def reveal(options):
    """The picture chosen in its folder, or the folder alone where the file manager cannot do it."""
    shown = subprocess.run(['gdbus', 'call', '--session', '--dest', 'org.freedesktop.FileManager1', '--object-path', '/org/freedesktop/FileManager1',
                            '--method', 'org.freedesktop.FileManager1.ShowItems', json.dumps([Path(options.file).as_uri()]), ''], capture_output=True)
    if shown.returncode:
        subprocess.Popen(['xdg-open', str(Path(options.file).parent)], start_new_session=True)
    return {}


def keep(options):
    """Saves a picture that was only copied."""
    path = free(folder())
    shutil.copyfile(inside(options.file), path)
    return {'file': str(path), 'saved': True}


def copy(options):
    copy_image(options.file)
    return {'copied': True}


def main():
    parser = argparse.ArgumentParser()
    actions = parser.add_subparsers(required=True)
    for action, argument in ((freeze, None), (window, 'job'), (finish, 'job'), (read, 'job'), (open_file, 'file'), (keep, 'file'), (copy, 'file'), (reveal, 'file')):
        command = actions.add_parser(action.__name__.removesuffix('_file'))
        command.set_defaults(action=action)
        if argument:
            command.add_argument(argument)
    options = parser.parse_args()
    try:
        print(json.dumps(options.action(options)))
    except Exception as problem:  # The shell shows it: a capture that fails in silence looks like a dead key.
        print(json.dumps({'error': str(problem) or type(problem).__name__}))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
