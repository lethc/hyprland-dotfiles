import QtQuick
import QtTest
import "../../core/BarInk.js" as Ink

TestCase {
    name: "BarInk"
    readonly property var white: ({r: 0.91, g: 0.9, b: 0.94})
    readonly property var black: ({r: 0.07, g: 0.07, b: 0.09})

    function test_light_ink_over_a_light_wallpaper_flips() {
        verify(Ink.shouldFlip(0.75, black, "clear", white));
        verify(Ink.shouldFlip(0.75, black, "transparent", white));
    }
    function test_light_ink_over_a_dark_wallpaper_stays() {
        verify(!Ink.shouldFlip(0.02, black, "clear", white));
        verify(!Ink.shouldFlip(0.1, black, "clear", white));
    }
    function test_dark_ink_over_a_dark_wallpaper_flips() {
        verify(Ink.shouldFlip(0.02, white, "clear", black));
        verify(!Ink.shouldFlip(0.75, white, "clear", black));
    }
    function test_unknown_backdrop_keeps_the_theme_ink() {
        verify(!Ink.shouldFlip(-1, black, "clear", white));
        verify(!Ink.shouldFlip(undefined, black, "clear", white));
        verify(!Ink.shouldFlip(NaN, black, "clear", white));
    }
    function test_a_dark_tint_protects_the_ink() {
        // The same pale wallpaper loses its white text without material, but not under the standard bar.
        verify(Ink.shouldFlip(0.6, black, "clear", white));
        verify(!Ink.shouldFlip(0.6, black, "standard", white));
    }
    function test_flipped_ink_turns_the_luma_and_keeps_the_tint() {
        const light = Ink.flipped({r: 1, g: 1, b: 1});
        verify(light.r < 0.1 && light.r === light.g && light.g === light.b);
        const muted = Ink.flipped({r: 0.62, g: 0.59, b: 0.73});
        verify(muted.b > muted.r && muted.b > muted.g);
        verify(Ink.luminance(muted) < Ink.luminance({r: 0.62, g: 0.59, b: 0.73}));
        const dark = Ink.flipped(black);
        verify(Ink.luminance(dark) > 0.5);
    }
    function test_contrast_ratio() {
        compare(Ink.contrast(1, 0), 21);
        compare(Ink.contrast(0.3, 0.3), 1);
    }
}
