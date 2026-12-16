.pragma library

// When is the ink of a see-through bar lost against the wallpaper behind it? Light text on a
// light wallpaper (or dark on dark) has no contrast, and the bar has little material to supply one.
// Where the wallpaper is light or dark all along, the bar swaps the light/dark of its neutral
// text and glyphs (assets/shaders/bar-ink.frag). Where it is both (a pale sky with a dark window
// frame), neither ink works everywhere and the bar gets a scrim, a darker (or, for a light theme,
// lighter) tint like macOS's, strong enough for the theme's own ink.
//
// A strip describes the wallpaper under one bar: {mean, low, high}, relative luminances
// (scripts/bar-backdrop.py), the last two the 10th and 90th percentiles of its cells.
//
// A light theme's own scheme, dark ink on a light fade, belongs to a light wallpaper. Over one that is
// not (a forest, a dusk) the fade would only wash it out, so the bar takes the dark scheme, as in
// a dark theme: the theme's ink for the fade, the turned ink for the text, whatever the theme is.
// See `scheme` and `planFor`; `plan` works on whichever pair of tint and ink it is handed.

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

// The Skyline bar is a fade: the theme's background, strongest at the top edge of the screen and
// thinning out as it goes down, past the bar's own bottom edge, until the wallpaper is bare again.
// There is no line where it ends. Its opacity at a distance y from the top edge, for a fade
// that ends at `total` px, is top * (1 - y / total) ^ fadePower.
var fadeBase = 0.5;   // opacity at the top edge when the wallpaper asks for nothing more
var fadeReach = 96;   // px the fade goes on below the bar (about four bars, as the macOS menu bar casts)
var fadePower = 1.4;  // 1 would be a straight ramp; more keeps it dark longer, then lets go sooner
var typicalBar = 24;  // the bar's height, for estimates that have no real one at hand

function fadeAlpha(y, total, top) {
    return y >= total ? 0 : top * Math.pow(1 - y / total, fadePower);
}

// The share of the top opacity that is left where the text sits, the middle of the bar.
function textShare(height) {
    return Math.pow(1 - (height / 2) / (height + fadeReach), fadePower);
}

// The opacity at the top edge that leaves `scrim` behind the text (never less than fadeBase).
function fadeTop(scrim, height) {
    return Math.min(1, Math.max(fadeBase, scrim / textShare(height)));
}

// The glass bar: a light tint of the theme's background over the blurred wallpaper, on a soft
// shadow of its own: the opacity of the tint, and of the shadow at the bar's lower edge.
var glassTint = 0.3;
var glassShadow = 0.3;

// How much of the theme's background tints the bar behind its text: none without material.
function tintAlpha(material) {
    return material === "gradient" ? fadeBase * textShare(typicalBar) : material === "glass" ? glassTint : 0;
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

var paleBackdrop = 0.3;  // mean luminance from which a wallpaper counts as light (about L* 61)

// The tint of the fade and the ink the text is drawn in, for a theme whose background is `tint`
// and whose text is `ink`: the theme's own pair, or, for a light theme over a wallpaper that is not
// light, its ink as the tint and the turned ink as the text. `dark` says which one it is.
function scheme(strip, tint, ink) {
    if (!known(strip) || strip.mean >= paleBackdrop || luminance(tint) <= luminance(ink))
        return {dark: false, tint: tint, ink: ink};
    return {dark: true, tint: ink, ink: flipped(ink)};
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
var scrimFloor = 0.4; // just over what the fade gives the text by itself
var scrimCeiling = 0.85;

// The weakest scrim that gives the ink its good contrast, if any does.
function scrimFor(strip, tint, ink) {
    for (let alpha = scrimFloor; alpha < scrimCeiling; alpha += 0.05) {
        if (worst(strip, tint, alpha, ink) >= good)
            return alpha;
    }
    return scrimCeiling;
}

// What should a bar with this material ("none", "gradient" or "glass") do for its ink: {flip: bool, scrim: alpha or 0}.
//  - the theme's ink is readable all along the strip: leave it;
//  - the turned ink is: turn it;
//  - neither is, but the wallpaper is nearly uniform: whichever is better, if acceptable;
//  - otherwise the wallpaper is light and dark by turns (or too mid-toned): a scrim.
function plan(strip, tint, material, ink) {
    const none = {flip: false, scrim: 0};
    if (!known(strip) || !["none", "gradient", "glass"].includes(material))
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

// What the bar should do, as `plan` does but for the theme's own colours: {dark, flip, scrim}.
// `dark`: the fade is the theme's ink, not its background. `flip`: turn the neutral ink of the
// theme over (in the dark scheme that is already the case, so it is turned back only if the
// plan itself turns its light ink over). `scrim`: as in `plan`, in the chosen scheme.
function planFor(strip, tint, material, ink) {
    const chosen = scheme(strip, tint, ink);
    const result = plan(strip, chosen.tint, material, chosen.ink);
    return {dark: chosen.dark, flip: chosen.dark !== result.flip, scrim: result.scrim};
}
