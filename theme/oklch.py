"""sRGB <-> OKLCH, for colours that must look equally bright whatever their hue.

HSL lightness is not perceptual: at the same HSL lightness a green or a yellow is several times
as luminous as a blue. OKLCH separates the perceived lightness from the chroma and the hue.
"""
import math


def _linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def _gamma(value):
    value = min(1.0, max(0.0, value))
    return 12.92 * value if value <= 0.0031308 else 1.055 * value ** (1 / 2.4) - 0.055


def oklch(red, green, blue):
    """Lightness, chroma and hue (degrees) of an sRGB colour (0..1 channels) in OKLCH."""
    red, green, blue = _linear(red), _linear(green), _linear(blue)
    long = (0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue) ** (1 / 3)
    medium = (0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue) ** (1 / 3)
    short = (0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue) ** (1 / 3)
    lightness = 0.2104542553 * long + 0.7936177850 * medium - 0.0040720468 * short
    a = 1.9779984951 * long - 2.4285922050 * medium + 0.4505937099 * short
    b = 0.0259040371 * long + 0.7827717662 * medium - 0.8086757660 * short
    return lightness, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360.0


def from_oklch(lightness, chroma, hue):
    """An sRGB colour (0..1 channels); the chroma is reduced until the colour fits the gamut."""
    for _ in range(60):
        a = chroma * math.cos(math.radians(hue))
        b = chroma * math.sin(math.radians(hue))
        long = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3
        medium = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3
        short = (lightness - 0.0894841775 * a - 1.2914855480 * b) ** 3
        rgb = (4.0767416621 * long - 3.3077115913 * medium + 0.2309699292 * short,
               -1.2684380046 * long + 2.6097574011 * medium - 0.3413193965 * short,
               -0.0041960863 * long - 0.7034186147 * medium + 1.7076147010 * short)
        if all(-0.001 <= value <= 1.001 for value in rgb):
            return tuple(_gamma(value) for value in rgb)
        chroma *= 0.95
    return (_gamma(lightness),) * 3
