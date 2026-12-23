"""Folders and file managers that follow the palette accent, as a small generated icon theme.

The Nirvana folders (and the Dolphin/Files icons) are SVG drawn in one blue. This copies the folder family of the
selected icon theme, rotates the blue to the accent's hue and saves the result as a
theme that inherits from the original, so GTK, Qt/Dolphin and the Quickshell desktop
all see the recoloured folders through their normal icon lookup. Nothing in the
original themes is edited.

Apps only reload icons when the theme *name* changes, so the generated theme alternates
between two names (Nirvana-Accent-A and -B): a new accent is written to the unused one
and selected, and the same accent keeps the name it already has.
"""
import colorsys
import os
from pathlib import Path
import re
import shutil
import tempfile
from urllib.parse import unquote, urlparse

from oklch import from_oklch, oklch

PREFIX = 'Nirvana-Accent-'
SLOTS = ('A', 'B')
MARKER = '.hypr-theme-generated'
REVISION = '10'
# The folder family: folder, folder-open, folder-documents, inode-directory, user-home...
FAMILY = re.compile(r'^(folder|inode-directory$|user-home$|user-desktop$)')
# The colours a folder can be given one by one (Dolphin's "New folder" dialog). They stay as drawn, and go
# along with the generated theme: Qt gives up on `folder-green` at its `folder` before looking further.
PRESETS = re.compile(r'^folder-(black|blue|brown|cyan|green|grey|magenta|orange|red|violet|yellow)$')
# The monochrome symbols of the Places sidebar (Dolphin, GTK file choosers). The generated theme comes
# first in the lookup, so its coloured `user-home` & co would shadow them; carrying the symbolic ones
# along, painted in the accent, keeps the sidebar monochrome and still adaptive.
SYMBOLIC_PLACES = tuple(name + '-symbolic' for name in (
    'user-home', 'user-desktop', 'user-trash', 'user-trash-full', 'folder-documents', 'folder-download',
    'folder-downloads', 'folder-music', 'folder-pictures', 'folder-videos', 'folder-network',
    'folder-publicshare', 'folder-templates', 'network-workgroup', 'document-open-recent', 'folder-open-recent',
    # the Devices section
    'drive-harddisk', 'drive-harddisk-solidstate', 'drive-removable-media', 'drive-removable-media-usb',
    'drive-optical', 'media-flash'))
# "Modified today/yesterday": mono calendar icons that the sidebar asks for by these plain names.
PLAIN_SYMBOLS = ('go-jump-today', 'view-calendar-day')
# Drives in the sidebar are asked for by plain names (drive-harddisk-root...) at these sizes.
SMALL_SIZES = (16, 22, 24)
DEVICES = re.compile(r'^(drive-|media-flash)')
# Dolphin asks for the trash by its plain name, which Nirvana draws as a different, white bin: the
# sidebar would show one odd icon, so those names get the same accent-painted symbols.
PLAIN_ALIASES = {'user-trash': 'user-trash-symbolic', 'user-trash-full': 'user-trash-full-symbolic'}
# The theme's own bin drawings stay reachable under these names, for the places that should keep
# showing them (the Quickshell dock).
CLASSIC = {name + '-classic': name for name in PLAIN_ALIASES}
# The file managers' own icons (Dolphin, Files/Nautilus, Thunar...) are drawn in the same blue.
FILE_MANAGERS = re.compile(r'^(dde-file-manager|dolphin|file-manager|system-file-manager|user-file-manager|'
                           r'org\.kde\.dolphin|org\.gnome\.Nautilus|org\.gnome\.Files|nautilus|'
                           r'io\.elementary\.files|org\.xfce\.thunar|[Tt]hunar|thunar-filemanager|pcmanfm)$')
# The blue of the Nirvana folders, in OKLCH: mean hue and the accent chroma that keeps them as drawn.
# Colours are rotated there, not in HSL: OKLCH keeps the *perceived* lightness, so a lime or teal
# accent is no brighter than the blue it replaces (at equal HSL lightness green is three times as
# luminous as blue and the folders glare).
REFERENCE_HUE = 262.0
REFERENCE_CHROMA = 0.173
MIN_FACTOR = 0.45
# Only clearly blue colours are rotated; whites, greys and other emblem colours stay.
BLUE = (185.0, 255.0)
MIN_SATURATION = 0.3
# An accent this close to the reference blue leaves the folders as drawn.
IDENTICAL_DEGREES = 6.0
IDENTICAL_FACTOR = 0.8
COLOUR = re.compile(r'#([0-9a-fA-F]{6})\b')


def icons_home():
    return Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share')) / 'icons'


def accent_shift(accent):
    """Hue rotation (degrees) and chroma factor that turn the reference blue into `accent`."""
    value = accent.lstrip('#')
    _, chroma, hue = oklch(*(int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)))
    factor = min(1.0, max(MIN_FACTOR, chroma / REFERENCE_CHROMA))
    return (hue - REFERENCE_HUE + 180.0) % 360.0 - 180.0, factor


def tint_svg(text, rotation, factor):
    """Rotate every blue colour of an SVG by `rotation` degrees (OKLCH) and scale its chroma."""
    if abs(rotation) < IDENTICAL_DEGREES and factor > IDENTICAL_FACTOR:
        return text

    def tint(match):
        value = match.group(1)
        red, green, blue = (int(value[i:i + 2], 16) / 255 for i in (0, 2, 4))
        hue, _, saturation = colorsys.rgb_to_hls(red, green, blue)
        if not (BLUE[0] <= hue * 360 <= BLUE[1]) or saturation < MIN_SATURATION:
            return match.group(0)
        lightness, chroma, hue = oklch(red, green, blue)
        red, green, blue = from_oklch(lightness, chroma * factor, (hue + rotation) % 360.0)
        return '#%02x%02x%02x' % (round(red * 255), round(green * 255), round(blue * 255))

    return COLOUR.sub(tint, text)


def accent_symbolic(text, accent):
    """A symbolic SVG painted in `accent`.

    The colour scheme hook is removed: with it, KDE and GTK would repaint the symbol in the
    text colour and the accent would never show.
    """
    colour = '#' + accent.lstrip('#').lower()
    text = re.sub(r'\s*<style\b[^>]*\bid="current-color-scheme"[^>]*>.*?</style>', '', text, flags=re.S)
    text = re.sub(r'\s+class="ColorScheme-[A-Za-z]+"', '', text)
    return re.sub(r'#[0-9a-fA-F]{6}\b|currentColor', colour, text)


def symbolic_places(found, accent):
    """The accent-painted SVG of every sidebar symbol among the icons `found`."""
    files = {}
    for name in SYMBOLIC_PLACES + PLAIN_SYMBOLS:
        uri = found.get(name)
        path = Path(unquote(urlparse(uri).path)) if uri else None
        if path and path.suffix == '.svg':
            try:
                files[name] = accent_symbolic(path.read_text(errors='replace'), accent)
            except OSError:
                pass
    for plain, symbol in PLAIN_ALIASES.items():
        if symbol in files:
            files[plain] = files[symbol]
    return files


def theme_chain_of(base):
    """The directories of `base` and everything it inherits from, nearest first."""
    from icon_runtime import icon_roots
    queue, seen = [base], []
    while queue:
        name = queue.pop(0)
        if not name or '/' in name or name in ('.', '..') or name in seen:
            continue
        seen.append(name)
        folder = next((root / name for root in icon_roots() if (root / name / 'index.theme').is_file()), None)
        if folder is None:
            continue
        yield folder
        for line in (folder / 'index.theme').read_text(errors='replace').splitlines():
            if line.startswith('Inherits='):
                queue.extend(part.strip() for part in line.split('=', 1)[1].split(','))


def small_devices(base, found, accent):
    """The sidebar-sized drive symbols painted in the accent, and the large artwork to keep.

    Nirvana draws drives as mono symbols at 16-24 px and in full colour above that, under one name.
    Returns {(size, name): svg} and {name: path of the large artwork}.
    """
    small = {}
    for theme in theme_chain_of(base):
        for size in SMALL_SIZES:
            for path in sorted((theme / 'devices' / str(size)).glob('*.svg')):
                if (size, path.stem) in small or not DEVICES.match(path.stem):
                    continue
                try:
                    text = path.read_text(errors='replace')
                except OSError:
                    continue
                if 'current-color-scheme' in text:
                    small[(size, path.stem)] = accent_symbolic(text, accent)
    large = {}
    for name in {name for _, name in small}:
        uri = found.get(name)
        path = Path(unquote(urlparse(uri).path)) if uri else None
        if path and path.parent.name not in map(str, SMALL_SIZES):
            large[name] = path
    return small, large


def classic_icons(found, files):
    """{new name: original artwork} for every plain name the accent symbols took over."""
    classic = {}
    for name, original in CLASSIC.items():
        uri = found.get(original)
        if original in files and uri:
            classic[name] = Path(unquote(urlparse(uri).path))
    return classic


def preset_folders(found):
    """The folders in a colour of their own, as they are drawn. A copy each, also of the one that is a
    link to `folder`: a link would lead to the tinted folder."""
    files = {}
    for name, uri in found.items():
        path = Path(unquote(urlparse(uri).path))
        # Only full drawings: some themes have just a small outline under these names.
        if PRESETS.match(name) and path.suffix == '.svg' and path.parent.name == 'scalable':
            files[name] = path.read_text(errors='replace')
    return files


def stamp(base, accent):
    return f'{base}|{accent.lower()}|{REVISION}'


def installation(base):
    """Changes when `base` is installed again, whose drawings may be others; empty while it is not there."""
    from icon_runtime import icon_roots
    for root in icon_roots():
        try:
            return str((root / base / 'index.theme').stat().st_ctime_ns)
        except OSError:
            continue
    return ''


def read_stamp(theme):
    try:
        for line in (theme / 'index.theme').read_text().splitlines():
            if line.startswith('X-Tint='):
                return line[len('X-Tint='):]
    except OSError:
        pass
    return None


def tinted_folders(found, rotation, factor):
    """The recoloured SVG of every folder name among `found` that has blue in it, plus its aliases."""
    files, links, done = {}, {}, {}
    for name, uri in sorted(found.items()):
        if not (FAMILY.match(name) or FILE_MANAGERS.match(name)) or PRESETS.match(name) or name.endswith('-symbolic'):
            continue
        path = Path(unquote(urlparse(uri).path))
        if path.suffix != '.svg':
            continue
        if path in done:
            if done[path]:
                links[name] = done[path]
            continue
        original = path.read_text(errors='replace')
        tinted = tint_svg(original, rotation, factor)
        done[path] = name if tinted != original else None
        if tinted != original:
            files[name] = tinted
    return files, links


def directory(name):
    """Where a recoloured icon lives in the generated theme: folders in places, file managers in apps."""
    return 'places/scalable' if FAMILY.match(name) or name in SYMBOLIC_PLACES + PLAIN_SYMBOLS or name in PLAIN_ALIASES else 'apps/scalable'


def write_theme(target, base, wanted, slot, files, links, small=None, large=None, classic=None):
    small, large, classic = small or {}, large or {}, classic or {}
    devices = [f'devices/{size}' for size in SMALL_SIZES if any(key[0] == size for key in small)]
    if large:
        devices.append('devices/scalable')
    sections = ''.join(f'\n[devices/{size}]\nSize={size}\nContext=Devices\nType=Fixed\n'
                       for size in SMALL_SIZES if f'devices/{size}' in devices)
    if large:
        sections += '\n[devices/scalable]\nSize=48\nContext=Devices\nType=Scalable\nMinSize=25\nMaxSize=512\n'
    index = ('[Icon Theme]\nName=Nirvana Accent ' + slot + '\n'
             'Comment=Nirvana folders and file managers recoloured to the accent colour; generated, do not edit\n'
             'Inherits=' + base + '\nDirectories=' + ','.join(['places/scalable', 'apps/scalable', *devices])
             + '\nHidden=true\nX-Tint=' + wanted + '\n\n'
             '[places/scalable]\nSize=48\nContext=Places\nType=Scalable\nMinSize=12\nMaxSize=512\n\n'
             '[apps/scalable]\nSize=48\nContext=Applications\nType=Scalable\nMinSize=12\nMaxSize=512\n'
             + sections)
    target.parent.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix='.nirvana-accent-', dir=target.parent))
    try:
        for name, text in files.items():
            (staging / directory(name)).mkdir(parents=True, exist_ok=True)
            (staging / directory(name) / (name + '.svg')).write_text(text)
        for alias, original in links.items():
            (staging / directory(alias)).mkdir(parents=True, exist_ok=True)
            link = staging / directory(alias) / (alias + '.svg')
            link.symlink_to(os.path.relpath(staging / directory(original) / (original + '.svg'), link.parent))
        for (size, name), text in small.items():
            (staging / f'devices/{size}').mkdir(parents=True, exist_ok=True)
            (staging / f'devices/{size}' / (name + '.svg')).write_text(text)
        for name, path in large.items():
            (staging / 'devices/scalable').mkdir(parents=True, exist_ok=True)
            (staging / 'devices/scalable' / (name + path.suffix)).symlink_to(path)
        for name, path in classic.items():
            (staging / 'places/scalable').mkdir(parents=True, exist_ok=True)
            # A copy, not a link: the shell re-maps an icon by its file name, and a link
            # resolves back to `user-trash`, which is the repainted one.
            (staging / 'places/scalable' / (name + path.suffix)).write_bytes(path.read_bytes())
        (staging / 'index.theme').write_text(index)
        (staging / MARKER).write_text('hypr-theme folder tint\n')
        staging.chmod(0o755)
        if target.exists():
            shutil.rmtree(target)
        os.replace(staging, target)
    except BaseException:
        shutil.rmtree(staging, ignore_errors=True)
        raise


def ensure(base, accent, current=None, icons=None, before_write=None, lookup=None):
    """Return the icon theme to select: the generated one for `base` and `accent`, or `base` itself.

    `current` is the theme in use now; the new colours go to the other slot so apps see a new name.
    `base` is returned when it has no blue folders or a folder of that name is not ours to replace.
    `before_write` is called just before a theme is generated, for callers that report slow work.
    `lookup` gives the icons of a theme by name, for callers that keep them; icon_map otherwise.
    """
    icons = icons or icons_home()
    installed = installation(base)
    wanted = stamp(base, accent) + '|' + installed
    for slot in SLOTS:
        theme = icons / (PREFIX + slot)
        if not (theme / MARKER).is_file():
            continue
        # While an installer swaps `base` for a new copy, what is in use stays.
        written = read_stamp(theme) or ''
        if written == wanted or not installed and written.startswith(wanted):
            return PREFIX + slot
    from icon_runtime import icon_map
    # Every icon of `base` by name.
    found = (lookup or icon_map)(base)
    rotation, factor = accent_shift(accent)
    files, links = tinted_folders(found, rotation, factor)
    if not files:
        return base
    files.update(symbolic_places(found, accent))
    files.update(preset_folders(found))
    slot = 'B' if current == PREFIX + 'A' else 'A'
    target = icons / (PREFIX + slot)
    if (target.exists() or target.is_symlink()) and not (target / MARKER).is_file():
        return base
    if before_write:
        before_write()
    write_theme(target, base, wanted, slot, files, links, *small_devices(base, found, accent),
                classic_icons(found, files))
    return PREFIX + slot
