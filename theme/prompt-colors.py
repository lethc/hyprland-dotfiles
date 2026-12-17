#!/usr/bin/env python3
"""Read palette/preferences as data and emit only validated Zsh colour tokens."""
import json
from pathlib import Path
import re
import sys

# Approximate foregrounds sampled from the user's Kali terminal reference.
KALI = ['#81b3b2', '#2f8bfe', '#ffffff', '#5f87af', '#ff0000']


def read(path):
    try:
        data = json.loads(Path(path).read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def colour(value, fallback):
    return value if isinstance(value, str) and re.fullmatch(r'#[0-9a-fA-F]{6}', value) else fallback


def luminance(value):
    rgb = [int(value[i:i+2], 16)/255 for i in (1, 3, 5)]
    linear = [c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4 for c in rgb]
    return sum(c*w for c, w in zip(linear, (.2126, .7152, .0722)))


def contrast(a, b):
    a, b = sorted((luminance(a), luminance(b)))
    return (b+.05)/(a+.05)


def path_colour(bg, text):
    """The directory is the strongest text of the prompt: white on dark terminals, and on
    light ones the palette's own text colour (black when even that does not read)."""
    return next(fg for fg in ('#ffffff', text, '#000000') if contrast(fg, bg) >= 4.5)


def readable(fg, bg, text, minimum=4.5):
    if contrast(fg, bg) >= minimum:
        return fg
    for step in range(1, 21):
        mix = '#' + ''.join(f'{round(int(fg[i:i+2],16)*(1-step/20)+int(text[i:i+2],16)*step/20):02x}' for i in (1,3,5))
        if contrast(mix, bg) >= minimum:
            return mix
    return text


def colours(palette, preferences):
    tokens = palette.get('colors', {})
    if not isinstance(tokens, dict):
        tokens = {}
    bg = colour(tokens.get('background'), '#16171a')
    text = colour(tokens.get('text'), '#eeeeee')
    path = path_colour(bg, text)
    if preferences.get('archLogoMode') == 'original':
        # Kali's own blues stay; only its white path has to follow a light terminal.
        return KALI[:2] + [path] + KALI[3:]
    accent = readable(colour(tokens.get('accent'), '#78abff'), bg, text)
    frame = readable(colour(tokens.get('muted'), '#a7adba'), bg, text, 3)
    git = readable(colour(tokens.get('blue'), accent), bg, text)
    error = readable(colour(tokens.get('red'), '#ff6478'), bg, text)
    return [frame, accent, path, git, error]


if __name__ == '__main__':
    print('\n'.join(colours(read(sys.argv[1]), read(sys.argv[2]))))
