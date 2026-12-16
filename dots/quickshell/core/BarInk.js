.pragma library

// When is the ink of a see-through bar lost against the wallpaper behind it? Light text on a
// light wallpaper (or dark on dark) has no contrast, and there is no material to supply one.
// The bar then swaps the light/dark of its neutral text and glyphs (assets/shaders/bar-ink.frag).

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

// backdrop: luminance of the wallpaper under the bar (negative or missing: unknown).
function shouldFlip(backdrop, tint, material, ink) {
    if (typeof backdrop !== "number" || !(backdrop >= 0))
        return false;
    const alpha = tintAlpha(material);
    const behind = backdrop * (1 - alpha) + luminance(tint) * alpha;
    const now = contrast(luminance(ink), behind);
    // Readable already, or flipping would not help much: leave the theme's ink alone.
    return now < 4.5 && contrast(luminance(flipped(ink)), behind) > now * 1.25;
}
