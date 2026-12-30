"""Desktop icon selection and inherited name lookup, without user-state edits."""
import configparser
import hashlib
import json
import os
from pathlib import Path
import tempfile


# Desktop styles drawn with the Nirvana icons; only Kali keeps Flat Remix. Sevi stays
# selectable for any style in Settings.
NIRVANA_STYLES = ('current', 'bottom', 'deepin', 'i3')
STYLES = ('current', 'bottom', 'deepin', 'kali', 'i3')

# Icon families offered in Settings: id -> (label, light theme, dark theme).
FAMILIES = {
    'nirvana': ('Nirvana', 'Nirvana-Light', 'Nirvana-Dark'),
    'sevi': ('SeviDDE', 'SeviDDE', 'SeviDDE-dark'),
    'flat-remix': ('Flat Remix', 'Flat-Remix-Blue-Light', 'Flat-Remix-Blue-Dark'),
    'whitesur': ('WhiteSur', 'WhiteSur-light', 'WhiteSur-dark'),
    'reversal': ('Reversal', 'Reversal', 'Reversal-dark'),
    'breeze': ('Breeze', 'breeze', 'breeze-dark'),
}


def uses_nirvana(style):
    return style in NIRVANA_STYLES


def default_family(style):
    if uses_nirvana(style):
        return 'nirvana'
    return 'flat-remix' if style == 'kali' else 'sevi'


def icon_roots():
    home = Path(os.environ.get('XDG_DATA_HOME', Path.home()/'.local/share'))
    return [home/'icons', Path.home()/'.icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]


def installed(family):
    """A family can be selected only with both its light and dark themes present."""
    if family not in FAMILIES:
        return False
    return all(any((root/theme/'index.theme').is_file() for root in icon_roots())
               for theme in FAMILIES[family][1:])


def available_families():
    return [{'id': name, 'label': FAMILIES[name][0]} for name in FAMILIES if installed(name)]


def family_for(style, preferences=None):
    """The family chosen for a style, or its default when unset, unknown or not installed."""
    chosen = (preferences or {}).get('iconSets', {})
    chosen = chosen.get(style) if isinstance(chosen, dict) else None
    return chosen if chosen in FAMILIES and installed(chosen) else default_family(style)


def adaptive_folders(style, preferences=None):
    """Whether Nirvana's folders follow the accent; on unless switched off (or the old global switch)."""
    preferences = preferences or {}
    chosen = preferences.get('adaptiveFolders', {})
    if isinstance(chosen, dict) and isinstance(chosen.get(style), bool):
        return chosen[style]
    return preferences.get('folderColor') != 'original'


def selected_theme(style, mode, family=None):
    family = family if family in FAMILIES else default_family(style)
    return FAMILIES[family][1 if mode == 'light' else 2]


def managed_theme(theme):
    return theme.startswith(('Flat-Remix-', 'Nirvana-'))


def theme_bases(name, roots):
    """The folders of theme NAME that have an index, the user's first. One theme can be in several roots:
    hicolor is, and the icons that the programs install are in the system one."""
    return [root/name for root in roots if (root/name/'index.theme').is_file()]


def icon_map(theme, inherited=True):
    """{name: file URI} of every icon of THEME and, unless told otherwise, of the themes it inherits."""
    roots = icon_roots()
    result = {}
    visited = set()

    def collect(base, index, first):
        directories = list(dict.fromkeys(
            index.get('Icon Theme', 'Directories', fallback='').split(',') +
            index.get('Icon Theme', 'ScaledDirectories', fallback='').split(',')))

        def priority(directory):
            context = index.get(directory, 'Context', fallback=directory.split('/')[0]).lower()
            rank = {'applications': 0, 'apps': 0, 'places': 1, 'mimetypes': 2,
                    'devices': 3, 'emblems': 4, 'actions': 5, 'status': 6}.get(context, 7)
            size = index.getint(directory, 'Size', fallback=0)
            return rank, 0 if directory.endswith('/scalable') else 1, -size, directory

        for directory in sorted((d for d in directories if d and '..' not in Path(d).parts
                                  and not Path(d).is_absolute()), key=priority):
            folder = base/directory
            if not folder.is_dir():
                continue
            with os.scandir(folder) as entries:
                icons = sorted(entries, key=lambda entry: entry.name)
            for icon in icons:
                stem, suffix = os.path.splitext(icon.name)
                # The programs' own symbols stay with Qt, which gives them the colour of the text.
                if not first and stem.endswith('-symbolic'):
                    continue
                # Most names repeat at other sizes: only the first one found is worth resolving.
                if suffix in ('.svg', '.png', '.xpm') and stem not in result and icon.is_file():
                    # A retargeted alias must also change the QML Image URL;
                    # otherwise Qt can keep displaying its cached old pixels.
                    result[stem] = Path(os.path.realpath(icon.path)).as_uri()

    def visit(name):
        if not name or name in visited or '/' in name or name in ('.', '..'):
            return
        visited.add(name)
        parents = []
        for position, base in enumerate(theme_bases(name, roots)):
            index = configparser.ConfigParser(interpolation=None, strict=False)
            index.read(base/'index.theme')
            collect(base, index, position == 0)
            parents += index.get('Icon Theme', 'Inherits', fallback='').split(',')
        if inherited:
            for parent in parents:
                visit(parent.strip())

    visit(theme)
    return result


def icon_fingerprint(theme):
    """A short string that changes when icons are added, removed or moved in THEME or in
    any theme it inherits. Walking every icon takes seconds; this only looks at the
    theme files and the directories that hold the icons, so a caller can keep the last
    icon_map() for as long as it stays the same."""
    roots = icon_roots()
    visited = set()
    parts = []

    def stamp(path):
        try:
            link, target = os.lstat(path), os.stat(path)
        except OSError:
            return 'missing'
        # A directory swapped for another, or a link pointed elsewhere, changes one of the three.
        return f'{link.st_mtime_ns}:{target.st_mtime_ns}:{target.st_ino}'

    def visit(name):
        if not name or name in visited or '/' in name or name in ('.', '..'):
            return
        visited.add(name)
        bases = theme_bases(name, roots)
        if not bases:
            parts.append(f'{name}:absent')
        parents = []
        for base in bases:
            index = configparser.ConfigParser(interpolation=None, strict=False)
            index.read(base/'index.theme')
            parts.append(f'{base}:{stamp(base/"index.theme")}')
            listed = (index.get('Icon Theme', 'Directories', fallback='').split(',') +
                      index.get('Icon Theme', 'ScaledDirectories', fallback='').split(','))
            for directory in sorted({d for d in listed if d and '..' not in Path(d).parts and not Path(d).is_absolute()}):
                parts.append(f'{base/directory}:{stamp(base/directory)}')
            parents += index.get('Icon Theme', 'Inherits', fallback='').split(',')
        for inherited in parents:
            visit(inherited.strip())

    visit(theme)
    return hashlib.sha1('\n'.join(parts).encode()).hexdigest()


class IconMaps:
    """icon_map() with a memory on disk, for one palette change.

    A new accent only rewrites the few icons of the generated theme, so the thousands of the theme it
    inherits are walked again only when that one's fingerprint changes.
    """

    def __init__(self, folder):
        self.folder = Path(folder)
        self.maps = {}

    def get(self, theme, base=None):
        """The map of THEME; BASE is the theme it inherits from when THEME is the generated one."""
        if base and base != theme:
            return self.get(base) | icon_map(theme, inherited=False)
        if theme not in self.maps:
            self.maps[theme] = self._kept(theme)
        return self.maps[theme]

    def _kept(self, theme):
        path = self.folder / f'{theme}.json'
        fingerprint = icon_fingerprint(theme)
        try:
            kept = json.loads(path.read_text())
            if kept['fingerprint'] == fingerprint and isinstance(kept['icons'], dict):
                return kept['icons']
        except (OSError, ValueError, KeyError, TypeError):
            pass
        icons = icon_map(theme)
        try:
            self.folder.mkdir(parents=True, exist_ok=True)
            descriptor, pending = tempfile.mkstemp(prefix='.icons-', dir=self.folder)
            with os.fdopen(descriptor, 'w') as stream:
                json.dump({'fingerprint': fingerprint, 'icons': icons}, stream, ensure_ascii=False)
            os.replace(pending, path)
        except OSError:
            pass  # only slower the next time
        return icons

    def forget(self):
        """Walk everything again next time."""
        self.maps = {}
        for path in self.folder.glob('*.json'):
            path.unlink(missing_ok=True)
