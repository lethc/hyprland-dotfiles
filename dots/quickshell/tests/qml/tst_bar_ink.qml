import QtQuick
import QtTest
import "../../core/BarInk.js" as Ink

TestCase {
    name: "BarInk"
    readonly property var white: ({r: 0.91, g: 0.9, b: 0.94})
    readonly property var black: ({r: 0.07, g: 0.07, b: 0.09})
    // Strips as scripts/bar-backdrop.py reports them.
    readonly property var paleSky: ({mean: 0.74, low: 0.70, high: 0.78})
    readonly property var night: ({mean: 0.02, low: 0.01, high: 0.04})
    readonly property var skyAndFrame: ({mean: 0.75, low: 0.175, high: 1.0})
    readonly property var midGrey: ({mean: 0.2, low: 0.19, high: 0.21})

    function test_light_ink_over_a_uniformly_light_wallpaper_flips() {
        for (const material of ["clear", "transparent"]) {
            const plan = Ink.plan(paleSky, black, material, white);
            verify(plan.flip, material);
            compare(plan.scrim, 0);
        }
    }
    function test_light_ink_over_a_dark_wallpaper_stays() {
        compare(JSON.stringify(Ink.plan(night, black, "clear", white)), '{"flip":false,"scrim":0}');
    }
    function test_dark_ink_over_a_dark_wallpaper_flips() {
        verify(Ink.plan(night, white, "clear", black).flip);
        verify(!Ink.plan(paleSky, white, "clear", black).flip);
    }
    function test_a_wallpaper_light_and_dark_by_turns_gets_a_scrim() {
        // A pale sky with a dark window frame: white text is lost on the sky, dark text on the frame.
        for (const material of ["clear", "transparent"]) {
            const plan = Ink.plan(skyAndFrame, black, material, white);
            verify(!plan.flip, material);
            verify(plan.scrim >= 0.5 && plan.scrim <= 0.85, material + " " + plan.scrim);
        }
        // The same goes for a light theme over a mostly dark wallpaper with a bright part.
        const light = Ink.plan({mean: 0.3, low: 0.01, high: 0.8}, white, "clear", black);
        verify(!light.flip);
        verify(light.scrim > 0);
    }
    function test_the_scrim_really_gives_the_ink_contrast() {
        const plan = Ink.plan(skyAndFrame, black, "transparent", white);
        verify(Ink.worst(skyAndFrame, black, plan.scrim, white) >= 4.5);
        // ...and is the weakest one that does: a notch less would not.
        verify(Ink.worst(skyAndFrame, black, plan.scrim - 0.05, white) < 4.5 || plan.scrim === 0.5);
    }
    function test_a_uniform_mid_tone_keeps_the_ink_instead_of_a_scrim() {
        const plan = Ink.plan(midGrey, black, "clear", white);
        compare(plan.scrim, 0);
    }
    function test_unknown_backdrop_changes_nothing() {
        for (const strip of [null, undefined, -1, 0.5, {mean: -1, low: -1, high: -1}, {mean: 0.5}])
            compare(JSON.stringify(Ink.plan(strip, black, "clear", white)), '{"flip":false,"scrim":0}');
        verify(!Ink.known({mean: NaN, low: 0, high: 0}));
        verify(Ink.known(skyAndFrame));
    }
    function test_the_standard_bar_has_material_of_its_own() {
        compare(JSON.stringify(Ink.plan(skyAndFrame, black, "standard", white)), '{"flip":false,"scrim":0}');
        compare(JSON.stringify(Ink.plan(paleSky, black, "standard", white)), '{"flip":false,"scrim":0}');
    }
    function test_a_tint_blends_in_encoded_values() {
        // 60% of a near-black tint over white: encoded 0.4 + 0.04 is about 0.44, ~0.16 in light.
        const result = Ink.behind(1, black, 0.6);
        verify(result > 0.13 && result < 0.2, "" + result);
        compare(Ink.behind(0.5, black, 0), 0.5);
    }
    function test_flipped_ink_turns_the_luma_and_keeps_the_tint() {
        const light = Ink.flipped({r: 1, g: 1, b: 1});
        verify(light.r < 0.1 && light.r === light.g && light.g === light.b);
        const muted = Ink.flipped({r: 0.62, g: 0.59, b: 0.73});
        verify(muted.b > muted.r && muted.b > muted.g);
        verify(Ink.luminance(muted) < Ink.luminance({r: 0.62, g: 0.59, b: 0.73}));
        verify(Ink.luminance(Ink.flipped(black)) > 0.5);
    }
    function test_contrast_ratio() {
        compare(Ink.contrast(1, 0), 21);
        compare(Ink.contrast(0.3, 0.3), 1);
    }
}
