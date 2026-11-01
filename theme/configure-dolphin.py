#!/usr/bin/env python3
"""Give Dolphin symbolic Places icons and explicit colored home-folder icons."""
import argparse
import errno
import json
import os
from pathlib import Path
import re
import tempfile
from xml.dom import minidom

FOLDERS = {'Desktop': 'folder-desktop', 'Documents': 'folder-documents',
           'Downloads': 'folder-downloads', 'Music': 'folder-music',
           'Pictures': 'folder-pictures', 'Videos': 'folder-videos'}
SIDEBAR = {name: name+'-symbolic' for name in
           ('user-home', 'user-desktop', 'folder-documents', 'folder-downloads',
            'folder-music', 'folder-pictures', 'folder-videos', 'user-trash',
            'folder-network', 'network-workgroup', 'document-open-recent', 'folder-open-recent')}
VIEW_ATTRIBUTE = 'user.kde.fm.viewproperties#1'


def ini_value(text, section, key, value):
    lines = text.splitlines()
    start = next((i for i, line in enumerate(lines) if line.strip() == '['+section+']'), None)
    if start is None:
        return text.rstrip()+'\n\n['+section+']\n'+key+'='+value+'\n'
    end = next((i for i in range(start+1, len(lines)) if lines[i].lstrip().startswith('[')), len(lines))
    for i in range(start+1, end):
        if re.match(r'^\s*'+re.escape(key)+r'\s*=', lines[i]):
            lines[i] = key+'='+value
            break
    else:
        lines.insert(end, key+'='+value)
    return '\n'.join(lines)+'\n'


def sidebar_xml(data):
    document = minidom.parseString(data)
    changes = 0
    for bookmark in document.getElementsByTagName('bookmark'):
        for icon in bookmark.getElementsByTagNameNS(
                'http://www.freedesktop.org/standards/desktop-bookmarks', 'icon'):
            name = icon.getAttribute('name')
            if name in SIDEBAR:
                icon.setAttribute('name', SIDEBAR[name])
                changes += 1
    return (document.toxml(encoding='utf-8') if changes else data), changes


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_file() and path.read_bytes() == data:
        return
    mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    descriptor, temporary = tempfile.mkstemp(prefix='.dolphin-icons-', dir=path.parent)
    try:
        with os.fdopen(descriptor, 'wb') as stream:
            stream.write(data)
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def configure(home, data_home, state_home):
    backup_path = state_home/'hypr-theme/dolphin-icons-backup.json'
    backup = json.loads(backup_path.read_text()) if backup_path.exists() else {'files': {}, 'attributes': {}}
    updates = {}
    places = data_home/'user-places.xbel'
    changes = 0
    if places.is_file():
        updated, changes = sidebar_xml(places.read_bytes())
        updates[places] = updated
    for folder, icon in FOLDERS.items():
        directory = home/folder
        if directory.is_dir():
            path = directory/'.directory'
            if path.is_symlink():
                raise ValueError('Custom folder metadata symlink preserved: '+str(path))
            old = path.read_text() if path.exists() else ''
            updates[path] = ini_value(old, 'Desktop Entry', 'Icon', icon).encode()
    # Only the home view needs plain icons. Other folders retain their previews.
    try:
        old_attribute = os.getxattr(home, VIEW_ATTRIBUTE)
    except OSError as error:
        if error.errno not in (errno.ENODATA, errno.ENOTSUP):
            raise
        old_attribute = None
    for path in updates:
        backup['files'].setdefault(str(path), path.read_text() if path.exists() else None)
    backup['attributes'].setdefault(str(home), old_attribute.decode() if old_attribute else None)
    write(backup_path, (json.dumps(backup, ensure_ascii=False, indent=2)+'\n').encode())
    for path, data in updates.items():
        write(path, data)
    view = ini_value((old_attribute or b'[Dolphin]\nVersion=4\n').decode(),
                     'Dolphin', 'PreviewsShown', 'false').encode()
    try:
        os.setxattr(home, VIEW_ATTRIBUTE, view)
    except OSError as error:
        if error.errno != errno.ENOTSUP:
            raise
        path = home/'.directory'
        backup['files'].setdefault(str(path), path.read_text() if path.exists() else None)
        write(backup_path, (json.dumps(backup, ensure_ascii=False, indent=2)+'\n').encode())
        write(path, ini_value(path.read_text() if path.exists() else '',
                              'Dolphin', 'PreviewsShown', 'false').encode())
    return {'sidebarIcons': changes, 'folderMetadata': len(updates)-(1 if places in updates else 0),
            'backup': str(backup_path)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    home = Path.home()
    print(json.dumps(configure(home, Path(os.environ.get('XDG_DATA_HOME', home/'.local/share')),
                               Path(os.environ.get('XDG_STATE_HOME', home/'.local/state'))), ensure_ascii=False))
