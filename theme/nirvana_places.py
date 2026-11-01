"""Separate Deepin sidebar symbols from the original colored folder artwork."""
import configparser
import io
import os
from pathlib import Path
import re
import subprocess
import xml.etree.ElementTree as ET
from nirvana_dark import write_override

SYMBOLS = {
    'user-home-symbolic': ('places', 'user-home-symbolic'),
    'user-desktop-symbolic': ('places', 'user-desktop-symbolic'),
    'folder-documents-symbolic': ('places', 'folder-documents-symbolic'),
    'folder-downloads-symbolic': ('places', 'folder-downloads-symbolic'),
    'folder-music-symbolic': ('places', 'folder-music-symbolic'),
    'folder-pictures-symbolic': ('places', 'folder-pictures-symbolic'),
    'folder-videos-symbolic': ('places', 'folder-videos-symbolic'),
    'user-trash-symbolic': ('places', 'user-trash-symbolic'),
    # KFilePlacesModel appends -full to the bookmark's icon name.
    'user-trash-symbolic-full': ('places', 'user-trash-symbolic'),
    'user-trash-full-symbolic': ('places', 'user-trash-symbolic'),
    'folder-network-symbolic': ('devices', 'network-server-symbolic'),
    'network-workgroup-symbolic': ('devices', 'network-server-symbolic'),
    'computer-symbolic': ('devices', 'computer-symbolic'),
    'drive-harddisk-symbolic': ('devices', 'drive-harddisk-symbolic'),
    'document-open-recent-symbolic': ('places', 'document-open-recent-symbolic'),
    'folder-open-recent-symbolic': ('places', 'document-open-recent-symbolic'),
}


def apply_places(themes, modes=('Light', 'Dark')):
    """Install original symbolic shapes under distinct names in both variants."""
    themes = Path(themes)
    source = themes/'Nirvana-Fallback'
    count = 0
    rasters = {}
    for mode, ink in [('Light', '#232629'), ('Dark', '#e8edf5')]:
        if mode not in modes:
            continue
        theme = themes/('Nirvana-'+mode)
        if not theme.is_dir():
            continue
        glyphs = {}
        for name, (context, original) in SYMBOLS.items():
            path = source/context/'16'/(original+'.svg')
            if not path.is_file():
                continue
            root = ET.fromstring(path.read_bytes())
            root.set('color', ink)
            for element in root.iter():
                for attr in ('fill', 'stroke'):
                    if element.get(attr, '').lower() in ('#000000', '#000', 'black'):
                        element.set(attr, ink)
                if element.tag.rsplit('}', 1)[-1] == 'style' and element.text:
                    element.text = re.sub(r'(\.ColorScheme-Text\s*\{[^}]*\bcolor\s*:)\s*[^;}]+',
                                          lambda m: m[1]+ink, element.text)
            data = ET.tostring(root, encoding='utf-8', xml_declaration=True)
            glyphs[name] = data
            write_override(theme/'places/scalable'/(name+'.svg'), data)
            # Exact-size legacy entries take priority over scalable entries.
            for existing in (theme/'places').glob('*/'+name+'.svg'):
                write_override(existing, data)
            count += 1
        # Some device/trash rows use hardcoded normal icon names. Supply
        # monochrome small sizes and retain the original colored large sizes.
        small = {'user-trash': 'user-trash-symbolic', 'user-trash-full': 'user-trash-symbolic'}
        artwork = {}
        for path in (themes/'Nirvana').glob('*/*/*.png'):
            if path.parent.name.isdigit():
                artwork.setdefault(path.stem, []).append(path)
                if path.stem.startswith(('drive-harddisk', 'drive-removable-media')):
                    small[path.stem] = 'drive-harddisk-symbolic'
                elif path.stem == 'computer':
                    small[path.stem] = 'computer-symbolic'
        added = set()
        for name, symbol in small.items():
            if symbol not in glyphs or name not in artwork:
                continue
            context = 'places' if name.startswith('user-trash') else 'devices'
            for size in (16, 22, 24):
                path = theme/context/str(size)/(name+'.svg')
                write_override(path, glyphs[symbol])
                # KDE searches PNG across sizes before trying SVG. Matching
                # PNG glyphs stop a larger colored PNG winning in the sidebar.
                key = (glyphs[symbol], size)
                if key not in rasters:
                    rasters[key] = subprocess.run(
                        ['rsvg-convert', '-w', str(size), '-h', str(size)],
                        input=glyphs[symbol], stdout=subprocess.PIPE,
                        stderr=subprocess.PIPE, check=True).stdout
                write_override(path.with_suffix('.png'), rasters[key])
                added.add(path.parent.relative_to(theme).as_posix())
            for source_image in artwork[name]:
                if int(source_image.parent.name) < 32:
                    continue
                path = theme/context/source_image.parent.name/source_image.name
                path.parent.mkdir(parents=True, exist_ok=True)
                target = os.path.relpath(source_image, path.parent)
                if not path.is_symlink() or str(path.readlink()) != target:
                    path.unlink(missing_ok=True)
                    path.symlink_to(target)
                added.add(path.parent.relative_to(theme).as_posix())
        index_path = theme/'index.theme'
        if (theme/'places/scalable').is_dir() and index_path.is_file():
            index = configparser.ConfigParser(interpolation=None)
            index.optionxform = str
            index.read(index_path)
            directories = list(filter(None, index['Icon Theme'].get('Directories', '').split(',')))
            if 'places/scalable' not in directories:
                directories.append('places/scalable')
            directories.extend(sorted(added-set(directories)))
            index['Icon Theme']['Directories'] = ','.join(directories)
            index['places/scalable'] = {'Size': '16', 'Type': 'Scalable', 'MinSize': '12',
                                        'MaxSize': '512', 'Context': 'Places'}
            for directory in added:
                if not index.has_section(directory):
                    context, size = directory.split('/')
                    index[directory] = {'Size': size, 'Type': 'Fixed',
                                        'Context': 'Places' if context == 'places' else 'Devices'}
            output = io.StringIO()
            index.write(output, space_around_delimiters=False)
            write_override(index_path, output.getvalue().encode())
    return count
