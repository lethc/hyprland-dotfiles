"""Dark-only contrast overrides for original Bloom interface vectors.

The light variant and the shared artwork are read-only inputs. Replacing a
destination atomically also breaks old aliases without modifying their targets.
"""
import configparser
import os
from pathlib import Path
import re
import tempfile
import xml.etree.ElementTree as ET

INK = '#e8edf5'
CONTEXTS = {'actions': 'Actions', 'status': 'Status', 'devices': 'Devices',
            'places': 'Places', 'mimetypes': 'MimeTypes'}
DECLARATION = re.compile(r'(?<![\w-])(fill|stroke|color)\s*:\s*([^;}]+)')
ET.register_namespace('', 'http://www.w3.org/2000/svg')
ET.register_namespace('xlink', 'http://www.w3.org/1999/xlink')


def rgb(value):
    value = value.strip().lower().removesuffix('!important').strip()
    value = {'black': '#000000', 'white': '#ffffff'}.get(value, value)
    if re.fullmatch(r'#[0-9a-f]{3}', value):
        value = '#'+''.join(c*2 for c in value[1:])
    if re.fullmatch(r'#[0-9a-f]{6}', value):
        return tuple(int(value[i:i+2], 16) for i in (1, 3, 5))
    match = re.fullmatch(r'rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)', value)
    return tuple(map(int, match.groups())) if match else None


def dark_svg(data):
    """Recolor flat neutral symbols, including used currentColor CSS rules."""
    root = ET.fromstring(data)
    nodes = list(root.iter())
    if any(n.tag.rsplit('}', 1)[-1] in
           ('image', 'linearGradient', 'radialGradient', 'filter', 'mask', 'pattern') for n in nodes):
        return None
    classes = {c for n in nodes for c in n.get('class', '').split()}
    ids = {n.get('id') for n in nodes if n.get('id')}
    paints = []
    for node in nodes:
        paints.extend(node.get(key) for key in ('fill', 'stroke', 'color') if key in node.attrib)
        paints.extend(m[2] for m in DECLARATION.finditer(node.get('style', '')))
        if node.tag.rsplit('}', 1)[-1] == 'style':
            for selector, body in re.findall(r'([^{}]+)\{([^{}]*)\}', node.text or ''):
                # Unused Highlight palette entries must not disqualify a
                # single-color Text glyph, as with Bloom's search icon.
                used = (any(c in classes for c in re.findall(r'\.([\w-]+)', selector))
                        or any(i in ids for i in re.findall(r'#([\w-]+)', selector))
                        or not re.search(r'[.#]', selector))
                if used:
                    paints.extend(m[2] for m in DECLARATION.finditer(body))
    colors = []
    for paint in paints:
        parsed = rgb(paint)
        if parsed is None:
            if paint.strip() not in ('none', 'currentColor', 'inherit', 'transparent'):
                return None
            continue
        # Bloom's #536076 is a neutral blue-gray, not a colored illustration.
        if max(parsed)-min(parsed) > max(12, min(48, max(parsed)*.45)):
            return None
        colors.append(parsed)
    # Preserve actual light/dark cutouts and multitone illustrations. Their
    # negative spaces would disappear if both sides became the same color.
    if colors and max(max(c) for c in colors) >= 235 and min(max(c) for c in colors) < 192:
        return None
    root.attrib.setdefault('fill', INK)
    root.set('color', INK)
    def recolor(match):
        return match[1]+':'+INK if rgb(match[2]) is not None else match[0]
    for node in nodes:
        for key in ('fill', 'stroke', 'color'):
            if rgb(node.get(key, '')) is not None:
                node.set(key, INK)
        if 'style' in node.attrib:
            node.set('style', DECLARATION.sub(recolor, node.get('style')))
        if node.tag.rsplit('}', 1)[-1] == 'style' and node.text:
            node.text = DECLARATION.sub(recolor, node.text)
    return ET.tostring(root, encoding='utf-8', xml_declaration=True)


def write_override(path, data):
    if path.is_file() and not path.is_symlink() and path.read_bytes() == data:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    descriptor, pending = tempfile.mkstemp(prefix='.contrast-', dir=path.parent)
    try:
        with os.fdopen(descriptor, 'wb') as stream:
            stream.write(data)
        os.chmod(pending, 0o644)
        os.replace(pending, path)
    finally:
        Path(pending).unlink(missing_ok=True)


def apply_dark_interface(themes):
    """Add readable vectors only to Nirvana-Dark; return the override count."""
    themes = Path(themes)
    source, dark = themes/'Nirvana-Fallback', themes/'Nirvana-Dark'
    if not source.is_dir() or not dark.is_dir():
        return 0
    if dark.is_symlink():
        raise ValueError('Dark variant must have its own directory')
    directories = set()
    count = 0
    # Large folder/device/file artwork belongs to the shared colored theme.
    # A tiny monochrome places override must not replace that artwork in a dock.
    artwork = {p.stem for p in (themes/'Nirvana').glob('*/*/*.png')}
    for context in CONTEXTS:
        for original in sorted((source/context).glob('*/*.svg')):
            if not original.is_file() or 'disabled' in original.stem or not original.parent.name.isdigit():
                continue
            if context not in ('actions', 'status') and original.stem in artwork:
                continue
            try:
                converted = dark_svg(original.read_bytes())
            except ET.ParseError:
                continue
            if converted is None:
                continue
            destination = dark/original.relative_to(source)
            if not destination.parent.resolve().is_relative_to(dark.resolve()):
                raise ValueError('Dark override would write outside the dark variant')
            write_override(destination, converted)
            directories.add(destination.parent.relative_to(dark).as_posix())
            count += 1
    # A previously built archive may lack some of these dark directories.
    # The builder itself writes its index later, after all overrides exist.
    index_path = dark/'index.theme'
    if directories and index_path.is_file():
        index = configparser.ConfigParser(interpolation=None)
        index.optionxform = str
        index.read(index_path)
        listed = set(filter(None, index.get('Icon Theme', 'Directories', fallback='').split(',')))
        index['Icon Theme']['Directories'] = ','.join(sorted(listed | directories))
        for directory in directories:
            context, size = directory.split('/')
            if not index.has_section(directory):
                index[directory] = {'Size': size, 'Type': 'Fixed', 'Context': CONTEXTS[context]}
        import io
        output = io.StringIO()
        index.write(output, space_around_delimiters=False)
        write_override(index_path, output.getvalue().encode())
    return count
