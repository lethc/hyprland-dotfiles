"""Desktop icon selection and inherited name lookup, without user-state edits."""
import configparser
import os
from pathlib import Path


# Desktop styles drawn with the Nirvana icons; Kali has Flat Remix and i3 has Sevi.
NIRVANA_STYLES = ('current', 'bottom', 'deepin')


def uses_nirvana(style):
    return style in NIRVANA_STYLES


def selected_theme(style, mode):
    suffix = 'Light' if mode == 'light' else 'Dark'
    if uses_nirvana(style):
        return 'Nirvana-' + suffix
    if style == 'kali':
        return 'Flat-Remix-Blue-' + suffix
    return 'SeviDDE' if mode == 'light' else 'SeviDDE-dark'


def managed_theme(theme):
    return theme.startswith(('Flat-Remix-', 'Nirvana-'))


def icon_map(theme):
    home = Path(os.environ.get('XDG_DATA_HOME', Path.home()/'.local/share'))
    roots = [home/'icons', Path.home()/'.icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]
    result = {}
    visited = set()

    def visit(name):
        if not name or name in visited or '/' in name or name in ('.', '..'):
            return
        visited.add(name)
        base = next((root/name for root in roots if (root/name/'index.theme').is_file()), None)
        if base is None:
            return
        index = configparser.ConfigParser(interpolation=None, strict=False)
        index.read(base/'index.theme')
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
            for icon in sorted(folder.iterdir()):
                if icon.suffix in ('.svg', '.png', '.xpm') and icon.is_file():
                    # A retargeted alias must also change the QML Image URL;
                    # otherwise Qt can keep displaying its cached old pixels.
                    result.setdefault(icon.stem, icon.resolve().as_uri())
        for inherited in index.get('Icon Theme', 'Inherits', fallback='').split(','):
            visit(inherited.strip())

    visit(theme)
    return result
