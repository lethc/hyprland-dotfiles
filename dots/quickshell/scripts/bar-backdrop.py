#!/usr/bin/env python3
"""How light, and how uneven, is the wallpaper behind each bar?

Prints one JSON line, {"eDP-1": {"mean": 0.81, "low": 0.62, "high": 0.97}, ...}, whenever a
value changes. The numbers are relative luminances (0 black, 1 white, linear light as in
WCAG) of the strip of wallpaper under the top bar of every output: its mean, and the 10th
and 90th percentiles of its cells, which say how far light and dark parts of the picture
spread. "image" or "color" is the wallpaper itself, for the preview of the bar in Settings.
awww, the wallpaper daemon, names each output's image; its default resize mode
scales the image to cover the output and centres it, so the strip is the part of the image
that lands in the top STRIP pixels. Colour wallpapers need no image.
"""
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

STRIP = 32       # output pixels from the top edge: the bar and a little margin
INTERVAL = 3     # seconds between looks at `awww query`
SAMPLE = (96, 3)  # the strip is shrunk to this many cells before measuring
TAIL = 0.10       # share of the cells left out at each end: a thin pole is not the wallpaper

QUERY = re.compile(r'^:\s*(?P<name>[^:]+):\s*(?P<width>\d+)x(?P<height>\d+),\s*scale:\s*[\d.]+,\s*'
                   r'currently displaying:\s*(?P<kind>image|color):\s*(?P<value>.+?)\s*$')


def parse_query(text):
    """The outputs `awww query` lists: name, size and what each shows."""
    outputs = []
    for line in text.splitlines():
        match = QUERY.match(line)
        if match:
            item = match.groupdict()
            item['width'], item['height'] = int(item['width']), int(item['height'])
            outputs.append(item)
    return outputs


def channel(value):
    """sRGB (0..1) to linear light."""
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def relative_luminance(red, green, blue):
    """WCAG relative luminance of an sRGB colour with channels in 0..255."""
    return 0.2126 * channel(red / 255) + 0.7152 * channel(green / 255) + 0.0722 * channel(blue / 255)


def strip_box(image_width, image_height, width, height, strip=STRIP):
    """The part of an image, in its own pixels, that covers the top `strip` pixels of an output
    of width x height once it is scaled to cover the output and centred."""
    scale = max(width / image_width, height / image_height)
    left = (image_width * scale - width) / 2 / scale
    top = (image_height * scale - height) / 2 / scale
    right = left + width / scale
    bottom = top + min(strip, height) / scale
    return (max(0, round(left)), max(0, round(top)),
            min(image_width, max(round(left) + 1, round(right))), min(image_height, max(round(top) + 1, round(bottom))))


def summarize(cells):
    """Mean and the TAIL / 1-TAIL percentiles of a list of luminances."""
    ordered = sorted(cells)
    last = len(ordered) - 1
    return {'mean': sum(ordered) / len(ordered),
            'low': ordered[int(TAIL * last)],
            'high': ordered[last - int(TAIL * last)]}


def image_summary(path, width, height, strip=STRIP):
    from PIL import Image
    with Image.open(path) as image:
        image.seek(0)
        box = strip_box(image.width, image.height, width, height, strip)
        part = image.convert('RGB').crop(box).resize(SAMPLE, Image.Resampling.BOX)
    data = part.tobytes()
    return summarize([relative_luminance(*data[index:index + 3]) for index in range(0, len(data), 3)])


def color_luminance(value):
    digits = value.strip().lstrip('#')[:6].ljust(6, '0')
    return relative_luminance(int(digits[0:2], 16), int(digits[2:4], 16), int(digits[4:6], 16))


def color_summary(value):
    light = color_luminance(value)
    return {'mean': light, 'low': light, 'high': light}


class Backdrops:
    """Strip summary per output, measured again only when its image, size or file changes."""

    def __init__(self):
        self.cache = {}

    def measure(self, output):
        if output['kind'] == 'color':
            return color_summary(output['value'])
        path = Path(output['value'])
        key = (str(path), path.stat().st_mtime_ns, output['width'], output['height'])
        if key not in self.cache:
            if len(self.cache) >= 16:  # wallpapers rotate; do not keep every one of them
                self.cache.clear()
            self.cache[key] = image_summary(path, output['width'], output['height'])
        return self.cache[key]

    def read(self, query):
        result = {}
        for output in parse_query(query):
            try:
                strip = {name: round(value, 3) for name, value in self.measure(output).items()}
                result[output['name']] = {**strip, output['kind']: output['value']}
            except (OSError, ValueError):
                continue  # an unreadable wallpaper: no value, so the bar keeps its normal ink
        return result


def main():
    backdrops = Backdrops()
    last = None
    parent = os.getppid()
    # Quickshell closes our pipe on a reload or restart, but we only write when the wallpaper
    # changes: without this check we would idle on, forever, as an orphan.
    while os.getppid() == parent:
        try:
            query = subprocess.run(['awww', 'query'], capture_output=True, text=True, timeout=3).stdout
        except (OSError, subprocess.SubprocessError):
            query = ''
        current = backdrops.read(query)
        if current != last:
            print(json.dumps(current), flush=True)
            last = current
        time.sleep(INTERVAL)


if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
