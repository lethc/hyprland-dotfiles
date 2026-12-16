.pragma library

// When is the ink of a see-through bar lost against the wallpaper behind it? Light text on a
// light wallpaper (or dark on dark) has no contrast, and there is no material to supply one.
// Where the wallpaper is light or dark all along, the bar swaps the light/dark of its neutral
// text and glyphs (assets/shaders/bar-ink.frag). Where it is both (a pale sky with a dark window
// frame), neither ink works everywhere and the bar gets a scrim, a darker (or, for a light theme,
// lighter) tint like macOS's, strong enough for the theme's own ink.
//
// A strip describes the wallpaper under one bar: {mean, low, high}, relative luminances
// (scripts/bar-backdrop.py), the last two the 10th and 90th percentiles of its cells.

function channel(value) {
    return value <= 0.04045 ? value / 12.92 : Math.pow((value + 0.055) / 1.055, 2.4);
}

// WCAG relative luminance of a colour with r, g, b in 0..1.
function luminance(color) {
    return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
}

function contrast(first, second) {
    return (Math.max(first, second) + 0.05) / (Math.min(first, second) + 0.05);
}

// The same mapping as the shader: shift every channel so the (sRGB) luma turns over, which
// keeps the tint of the ink; 0.94 stops white from becoming pure black.
function flipped(color) {
    const luma = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b;
    const shift = (1 - 2 * luma) * 0.94;
    const clamp = value => Math.max(0, Math.min(1, value + shift));
    return {r: clamp(color.r), g: clamp(color.g), b: clamp(color.b)};
}

// How much of the theme's background tints the bar (BarSurface): none in "clear".
function tintAlpha(material) {
    return material === "clear" ? 0 : material === "transparent" ? 0.17 : 0.7;
}

function encode(linear) {
    return linear <= 0.0031308 ? linear * 12.92 : 1.055 * Math.pow(linear, 1 / 2.4) - 0.055;
}

// Luminance of a grey backdrop once a tint covers it. The compositor blends the encoded sRGB
// values, not light, so a 60% dark scrim leaves far more than 40% of a white wallpaper's light.
function behind(backdrop, tint, alpha) {
    const tintLuma = 0.2126 * tint.r + 0.7152 * tint.g + 0.0722 * tint.b;
    return channel(encode(backdrop) * (1 - alpha) + tintLuma * alpha);
}

function known(strip) {
    return !!strip && typeof strip === "object" && strip.mean >= 0 && strip.low >= 0 && strip.high >= 0;
}

// The weakest contrast the ink meets anywhere along the strip.
function worst(strip, tint, alpha, ink) {
    const light = luminance(ink);
    return Math.min(contrast(light, behind(strip.low, tint, alpha)), contrast(light, behind(strip.mean, tint, alpha)), contrast(light, behind(strip.high, tint, alpha)));
}

var good = 4.5;      // what small text should have
var minimum = 3;     // what is still acceptable if it cannot do better
var uniformRatio = 2; // light and dark ends of a strip closer than this contrast are one tone
var scrimFloor = 0.5; // the compositor's blur ignores bar pixels less opaque than this
var scrimCeiling = 0.85;

// The weakest scrim that gives the ink its good contrast, if any does.
function scrimFor(strip, tint, ink) {
    for (let alpha = scrimFloor; alpha < scrimCeiling; alpha += 0.05) {
        if (worst(strip, tint, alpha, ink) >= good)
            return alpha;
    }
    return scrimCeiling;
}

// What should a bar with this material do for its ink: {flip: bool, scrim: alpha or 0}.
//  - the theme's ink is readable all along the strip: leave it;
//  - the turned ink is: turn it;
//  - neither is, but the wallpaper is nearly uniform: whichever is better, if acceptable;
//  - otherwise the wallpaper is light and dark by turns (or too mid-toned): a scrim.
function plan(strip, tint, material, ink) {
    const none = {flip: false, scrim: 0};
    if (!known(strip) || material === "standard")
        return none;
    const alpha = tintAlpha(material);
    const now = worst(strip, tint, alpha, ink);
    if (now >= good)
        return none;
    const turned = worst(strip, tint, alpha, flipped(ink));
    if (turned >= good)
        return {flip: true, scrim: 0};
    const uniform = contrast(behind(strip.high, tint, alpha), behind(strip.low, tint, alpha)) < uniformRatio;
    if (uniform && Math.max(now, turned) >= minimum)
        return turned > now * 1.25 ? {flip: true, scrim: 0} : none;
    return {flip: false, scrim: scrimFor(strip, tint, ink)};
}
