"""Build a palette from the wallpaper's colours (the adaptive palette).

The wallpaper decides the mode (a bright image gives a light palette), the
neutral tint (its dominant hue) and the accent (its most vivid common colour).
Status colours keep their usual hues so red still means an error.
"""
import colorsys
import re
import subprocess
from pathlib import Path

from oklch import from_oklch, oklch

ID = 'wallpaper'
# Bumped when the colours a wallpaper gives change, so saved palettes are rebuilt.
GENERATOR = 6

# Fixed hues (degrees) for the status roles.
STATUS_HUES = {'red': 352, 'orange': 25, 'yellow': 45, 'green': 115,
               'cyan': 180, 'blue': 215, 'purple': 270}


def current_wallpaper():
    """The image awww shows, preferring the one most outputs share."""
    try:
        output = subprocess.run(['awww', 'query'], capture_output=True, text=True,
                                timeout=5, check=True).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    images = re.findall(r'currently displaying: image: (.+)$', output, re.M)
    images = [image.strip() for image in images if Path(image.strip()).is_file()]
    return max(images, key=images.count) if images else None


def hex_color(rgb):
    return '#' + ''.join(f'{round(max(0, min(1, c)) * 255):02x}' for c in rgb)


def hls(hue, lightness, saturation):
    return hex_color(colorsys.hls_to_rgb(hue % 1, lightness, saturation))


def luminance(color):
    channels = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(first, second):
    a, b = luminance(first), luminance(second)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


def readable(hue, lightness, saturation, against, minimum, darker):
    """Move the lightness away from the background until the contrast is met."""
    for _ in range(40):
        color = hls(hue, lightness, saturation)
        if contrast(color, against) >= minimum:
            return color
        lightness = max(0, lightness - 0.02) if darker else min(1, lightness + 0.02)
    return hls(hue, lightness, saturation)


# The brightest a dark palette's accent, selection and status colours may look (OKLCH lightness).
# HSL lightness lets lime, yellow and cyan glare at 0.85-0.9 while blues, reds and purples sit at
# 0.6-0.72; capping the perceived lightness keeps every wallpaper's colours as easy on the eyes.
DARK_ACCENT_LIGHTNESS = 0.74
DARK_STATUS_LIGHTNESS = 0.78
DARK_SELECTION_LIGHTNESS = 0.36
# And the most vivid: a pure green or magenta stays neon even at a calm lightness.
DARK_ACCENT_CHROMA = 0.17


def calm(color, max_lightness, max_chroma=None):
    """The colour, darkened to `max_lightness` and softened to `max_chroma` (OKLCH) when it exceeds
    them; the hue stays."""
    lightness, chroma, hue = oklch(*(int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    capped = min(lightness, max_lightness), chroma if max_chroma is None else min(chroma, max_chroma)
    if capped == (lightness, chroma):
        return color
    return hex_color(from_oklch(*capped, hue))


def sample(path):
    """(rgb, share) pairs of the image's main colours, and its mean luminance."""
    from PIL import Image
    with Image.open(path) as image:
        image.seek(0)
        small = image.convert('RGB')
        small.thumbnail((160, 160))
    quantized = small.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
    palette = quantized.getpalette()
    counts = quantized.getcolors() or []
    total = sum(count for count, _ in counts) or 1
    colors = [(tuple(c / 255 for c in palette[index * 3:index * 3 + 3]), count / total)
              for count, index in counts]
    mean = sum(share * (0.2126 * r + 0.7152 * g + 0.0722 * b) for (r, g, b), share in colors)
    return colors, mean


# Alternatives offered next to the automatic palette, like Android's wallpaper colours.
MAX_VARIANTS = 4
# Seeds closer than this on the colour wheel would give near-identical palettes.
MIN_HUE_GAP = 25 / 360
# Hue turns for palettes derived from the wallpaper's colour when it has too few
# of its own: neighbours on either side first, then the complement.
DERIVED_TURNS = (45 / 360, -45 / 360, 180 / 360)
PREVIEW_ROLES = ('background', 'surface', 'selection', 'border', 'text', 'accent', 'green', 'red')


def hue_gap(first, second):
    gap = abs(first - second) % 1
    return min(gap, 1 - gap)


def seeds(described):
    """The base (tint) and accent of the automatic palette, then other common,
    vivid colours of the image as alternative seeds, each a distinct hue."""
    def score(colour):
        hue, lightness, saturation, share = colour
        return share ** 0.5 * saturation * (1 - abs(lightness - 0.5) * 1.4)
    dominant = max(described, key=lambda c: c[3])
    base_hue, base_sat = dominant[0], min(dominant[2], 0.35)
    ranked = sorted(described, key=score, reverse=True)
    accent_hue, _, accent_sat, _ = ranked[0]
    accent_sat = min(max(accent_sat, 0.45), 0.72)
    if score(ranked[0]) < 0.02:
        # A grey wallpaper: a quiet accent in its own tint.
        accent_hue, accent_sat = base_hue, 0.35
    result = [(base_hue, base_sat, accent_hue, accent_sat)]
    taken = [accent_hue]
    for colour in ranked[1:]:
        hue, _, saturation, _ = colour
        if len(result) >= MAX_VARIANTS or score(colour) < 0.02:
            break
        if all(hue_gap(hue, other) >= MIN_HUE_GAP for other in taken):
            taken.append(hue)
            # Android-like: the seed tints the neutrals too, so each looks distinct.
            result.append((hue, min(saturation, 0.3), hue, min(max(saturation, 0.45), 0.72)))
    # A wallpaper of a single hue has no other colours to offer: like Android,
    # fill the gaps with palettes turned around the wallpaper's own colour.
    for turn in DERIVED_TURNS:
        if len(result) >= MAX_VARIANTS:
            break
        hue = (accent_hue + turn) % 1
        if all(hue_gap(hue, other) >= MIN_HUE_GAP for other in taken):
            taken.append(hue)
            result.append((hue, min(base_sat, 0.3), hue, accent_sat))
    return result


def roles(mode, base_hue, base_sat, accent_hue, accent_sat):
    dark = mode == 'dark'
    neutral = base_sat * (0.55 if dark else 0.45)
    if dark:
        background = hls(base_hue, 0.075, neutral)
        colors = {
            'background': background,
            'surface': hls(base_hue, 0.13, neutral),
            'surfaceAlt': hls(base_hue, 0.10, neutral),
            'selection': calm(hls(accent_hue, 0.22, min(accent_sat, 0.35)), DARK_SELECTION_LIGHTNESS),
            'border': hls(base_hue, 0.28, neutral),
            # A quiet hint of the accent, like the fixed palettes: not the accent itself.
            'activeBorder': hls(accent_hue, 0.27, min(accent_sat, 0.4) * 0.45),
            'inactiveBorder': hls(base_hue, 0.19, neutral),
            'text': hls(base_hue, 0.92, min(base_sat, 0.2)),
            'muted': readable(base_hue, 0.66, min(base_sat, 0.2), background, 4.5, False),
            'accent': calm(readable(accent_hue, 0.66, accent_sat, background, 4.5, False), DARK_ACCENT_LIGHTNESS, DARK_ACCENT_CHROMA),
        }
        colors['accentHover'] = calm(hls(accent_hue, min(0.82, colorsys.rgb_to_hls(
            *[int(colors['accent'][i:i + 2], 16) / 255 for i in (1, 3, 5)])[1] + 0.1), accent_sat),
            DARK_ACCENT_LIGHTNESS + 0.07, DARK_ACCENT_CHROMA)
        colors['onAccent'] = background
        status = {name: calm(readable(hue / 360, 0.7, 0.6, background, 4.5, False), DARK_STATUS_LIGHTNESS)
                  for name, hue in STATUS_HUES.items()}
    else:
        background = hls(base_hue, 0.955, neutral)
        colors = {
            'background': background,
            'surface': hls(base_hue, 0.985, neutral),
            'surfaceAlt': hls(base_hue, 0.92, neutral),
            'selection': hls(accent_hue, 0.86, min(accent_sat, 0.55)),
            'border': hls(base_hue, 0.8, neutral),
            'activeBorder': hls(accent_hue, 0.74, min(accent_sat, 0.4) * 0.45),
            'inactiveBorder': hls(base_hue, 0.86, neutral),
            'text': hls(base_hue, 0.14, min(base_sat, 0.25)),
            'muted': readable(base_hue, 0.42, min(base_sat, 0.2), background, 4.5, True),
            'accent': readable(accent_hue, 0.44, accent_sat, background, 4.5, True),
        }
        colors['accentHover'] = hls(accent_hue, 0.36, accent_sat)
        colors['onAccent'] = hls(base_hue, 0.98, 0.1)
        status = {name: readable(hue / 360, 0.42, 0.65, background, 4.5, True)
                  for name, hue in STATUS_HUES.items()}
    return colors | status


def build(path, mode=None, variant=0):
    """The palette for a wallpaper; mode is light or dark, else the image decides.

    variant 0 is the automatic choice; the others start from other colours of
    the image. The result lists every variant's preview colours.
    """
    colors, mean = sample(path)
    if not colors:
        raise ValueError('The wallpaper has no colours to read')
    mode = mode if mode in ('light', 'dark') else 'light' if mean > 0.6 else 'dark'
    described = [colorsys.rgb_to_hls(*rgb) + (share,) for rgb, share in colors]
    options = [roles(mode, *seed) for seed in seeds(described)]
    variant = variant if isinstance(variant, int) and 0 <= variant < len(options) else 0
    previews = [{role: option[role] for role in PREVIEW_ROLES} for option in options]
    return {'id': ID, 'name': 'Adaptativo · fondo de pantalla', 'mode': mode,
            'source': str(path), 'generator': GENERATOR, 'variant': variant,
            'variants': previews, 'colors': options[variant]}
