"""Flat Remix selection and name lookup, separate from tracked user settings."""
import configparser
import json
import os
from pathlib import Path


def default_theme(state):
    backup = state / 'icons-before-kali.json'
    return json.loads(backup.read_text()).get('theme', 'SeviDDE-dark') if backup.exists() else 'SeviDDE-dark'


def current_theme():
    config = configparser.ConfigParser(interpolation=None, strict=False)
    home = Path(os.environ.get('XDG_CONFIG_HOME', Path.home()/'.config'))
    config.read(home/'kdeglobals')
    return config.get('Icons', 'Theme', fallback='SeviDDE-dark')


def icon_map(theme):
    home = Path(os.environ.get('XDG_DATA_HOME', Path.home()/'.local/share'))
    roots = [home/'icons', Path.home()/'.icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]
    base = next((root/theme for root in roots if (root/theme/'index.theme').is_file()), None)
    if base is None:
        return {}
    index = configparser.ConfigParser(interpolation=None, strict=False)
    index.read(base/'index.theme')
    directories = index.get('Icon Theme', 'Directories', fallback='').split(',')
    directories.sort(key=lambda directory: (0 if directory == 'apps/scalable' else 1 if directory == 'places/scalable' else 2))
    result = {}
    for directory in directories:
        folder = base/directory
        if not folder.is_dir():
            continue
        for icon in sorted(folder.iterdir()):
            if icon.suffix in ('.svg', '.png', '.xpm') and icon.is_file():
                result.setdefault(icon.stem, icon.as_uri())
    return result
