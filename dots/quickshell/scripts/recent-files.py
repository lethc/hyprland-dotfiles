#!/usr/bin/env python3
"""Print the files applications opened last, as JSON, from the desktop's shared list.

GTK and KDE applications register what they open in recently-used.xbel. Only files that still
exist are listed, the last one used first, and never those an application marked as private.
"""
import json
import os
from pathlib import Path
import sys
from urllib.parse import unquote, urlsplit
import xml.etree.ElementTree as ElementTree

BOOKMARK = '{http://www.freedesktop.org/standards/desktop-bookmarks}'
PER_APPLICATION = 5


def recent(source):
    try:
        root = ElementTree.parse(source).getroot()
    except (OSError, ElementTree.ParseError):
        return []
    entries = []
    for bookmark in root.iter('bookmark'):
        url = urlsplit(bookmark.get('href', ''))
        applications = [{'name': item.get('name', ''), 'exec': item.get('exec', '')} for item in bookmark.iter(BOOKMARK + 'application')]
        if url.scheme != 'file' or url.netloc not in ('', 'localhost') or not applications or bookmark.find('.//' + BOOKMARK + 'private') is not None:
            continue
        used = max(bookmark.get('visited', ''), bookmark.get('modified', ''))
        entries.append((used, unquote(url.path), applications))
    shown, files = {}, []
    for _, path, applications in sorted(entries, key=lambda entry: entry[0], reverse=True):
        keys = [(item['name'], item['exec']) for item in applications]
        if all(shown.get(key, 0) >= PER_APPLICATION for key in keys) or not os.path.exists(path):
            continue
        for key in keys:
            shown[key] = shown.get(key, 0) + 1
        files.append({'path': path, 'name': os.path.basename(path.rstrip('/')) or path, 'apps': applications})
    return files


if __name__ == '__main__':
    data = Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share')
    print(json.dumps(recent(sys.argv[1] if len(sys.argv) > 1 else data / 'recently-used.xbel'), ensure_ascii=False))
