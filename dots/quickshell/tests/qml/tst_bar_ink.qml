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
        for (const material of ["none", "gradient"]) {
            const plan = Ink.plan(paleSky, black, material, white);
            verify(plan.flip, material);
            compare(plan.scrim, 0);
        }
    }
    function test_light_ink_over_a_dark_wallpaper_stays() {
        compare(JSON.stringify(Ink.plan(night, black, "none", white)), '{"flip":false,"scrim":0}');
    }
    function test_dark_ink_over_a_dark_wallpaper_flips() {
        verify(Ink.plan(night, white, "none", black).flip);
        verify(!Ink.plan(paleSky, white, "none", black).flip);
    }
    function test_a_wallpaper_light_and_dark_by_turns_gets_a_scrim() {
        // A pale sky with a dark window frame: white text is lost on the sky, dark text on the frame.
        for (const material of ["none", "gradient"]) {
            const plan = Ink.plan(skyAndFrame, black, material, white);
            verify(!plan.flip, material);
            verify(plan.scrim >= 0.4 && plan.scrim <= 0.85, material + " " + plan.scrim);
        }
        // The same goes for a light theme over a mostly dark wallpaper with a bright part.
        const light = Ink.plan({mean: 0.3, low: 0.01, high: 0.8}, white, "none", black);
        verify(!light.flip);
        verify(light.scrim > 0);
    }
    function test_the_scrim_really_gives_the_ink_contrast() {
        const plan = Ink.plan(skyAndFrame, black, "gradient", white);
        verify(Ink.worst(skyAndFrame, black, plan.scrim, white) >= 4.5);
        // ...and is the weakest one that does: a notch less would not.
        verify(Ink.worst(skyAndFrame, black, plan.scrim - 0.05, white) < 4.5 || plan.scrim === Ink.scrimFloor);
    }
    function test_a_uniform_mid_tone_keeps_the_ink_instead_of_a_scrim() {
        const plan = Ink.plan(midGrey, black, "none", white);
        compare(plan.scrim, 0);
    }
    function test_unknown_backdrop_changes_nothing() {
        for (const strip of [null, undefined, -1, 0.5, {mean: -1, low: -1, high: -1}, {mean: 0.5}])
            compare(JSON.stringify(Ink.plan(strip, black, "none", white)), '{"flip":false,"scrim":0}');
        verify(!Ink.known({mean: NaN, low: 0, high: 0}));
        verify(Ink.known(skyAndFrame));
    }
    function test_the_other_styles_have_material_of_their_own() {
        compare(JSON.stringify(Ink.plan(skyAndFrame, black, "standard", white)), '{"flip":false,"scrim":0}');
        compare(JSON.stringify(Ink.plan(paleSky, black, "standard", white)), '{"flip":false,"scrim":0}');
    }
    function test_the_fade_thins_out_to_nothing() {
        const total = 24 + Ink.fadeReach;
        compare(Ink.fadeAlpha(0, total, 0.5), 0.5);
        compare(Ink.fadeAlpha(total, total, 0.5), 0);
        compare(Ink.fadeAlpha(total + 10, total, 0.5), 0);
        let previous = 1;
        for (let y = 0; y <= total; y += 4) {
            const alpha = Ink.fadeAlpha(y, total, 0.5);
            verify(alpha <= previous, "monotonic at " + y);
            previous = alpha;
        }
    }
    function test_the_fade_gives_the_text_a_share_of_its_top_opacity() {
        const share = Ink.textShare(24);
        verify(share > 0.6 && share < 0.9, "" + share);
        compare(Ink.fadeAlpha(12, 24 + Ink.fadeReach, 1), share);
        // The theme's own tint is what a bar with a fade shows; nothing, without one.
        compare(Ink.tintAlpha("gradient"), Ink.fadeBase * Ink.textShare(Ink.typicalBar));
        compare(Ink.tintAlpha("none"), 0);
    }
    function test_the_glass_tints_lightly_and_asks_for_the_ink_like_any_see_through_bar() {
        compare(Ink.tintAlpha("glass"), Ink.glassTint);
        verify(Ink.glassTint > 0 && Ink.glassTint < Ink.tintAlpha("gradient") + 0.1);
        verify(Ink.plan(paleSky, black, "glass", white).flip);
        compare(JSON.stringify(Ink.plan(night, black, "glass", white)), '{"flip":false,"scrim":0}');
        const mixed = Ink.plan(skyAndFrame, black, "glass", white);
        verify(!mixed.flip && mixed.scrim >= Ink.scrimFloor && mixed.scrim <= 0.85, "" + mixed.scrim);
        verify(Ink.glassShadow > 0 && Ink.glassShadow < 0.5);
    }
    function test_the_fade_top_follows_the_scrim() {
        compare(Ink.fadeTop(0, 24), Ink.fadeBase);
        compare(Ink.fadeTop(0.1, 24), Ink.fadeBase);
        // A scrim is the opacity wanted behind the text, so the edge is stronger than it...
        const top = Ink.fadeTop(0.6, 24);
        verify(top > 0.6 && top < 1, "" + top);
        compare(Ink.fadeAlpha(12, 24 + Ink.fadeReach, top), 0.6);
        // ...up to fully opaque.
        compare(Ink.fadeTop(5, 24), 1);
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
    // A forest: mid-dark and a little uneven, as the wallpaper the dark scheme was made for.
    readonly property var forest: ({mean: 0.18, low: 0.04, high: 0.43})
    readonly property var lightInk: ({r: 0.106, g: 0.157, b: 0.176})   // a light theme's text
    readonly property var lightBackground: ({r: 0.95, g: 0.96, b: 0.96})

    function test_a_light_theme_keeps_its_scheme_over_a_light_wallpaper() {
        for (const strip of [paleSky, skyAndFrame, {mean: Ink.paleBackdrop, low: 0.2, high: 0.5}]) {
            const chosen = Ink.scheme(strip, lightBackground, lightInk);
            verify(!chosen.dark, JSON.stringify(strip));
            compare(chosen.tint, lightBackground);
        }
        const plan = Ink.planFor(paleSky, lightBackground, "gradient", lightInk);
        verify(!plan.dark);
        compare(plan.scrim, 0);
    }
    function test_a_light_theme_takes_the_dark_scheme_over_a_wallpaper_that_is_not_light() {
        for (const strip of [forest, night, midGrey, {mean: 0.29, low: 0.01, high: 0.8}]) {
            const chosen = Ink.scheme(strip, lightBackground, lightInk);
            verify(chosen.dark, JSON.stringify(strip));
            // The fade is the theme's ink, and the text is that ink turned over, so it is light.
            compare(chosen.tint, lightInk);
            verify(Ink.luminance(chosen.ink) > 0.5);
            verify(Ink.luminance(chosen.tint) < 0.1);
        }
    }
    function test_the_dark_scheme_turns_the_theme_ink_over_and_darkens_the_fade_as_much_as_the_text_needs() {
        const chosen = Ink.scheme(forest, lightBackground, lightInk);
        for (const material of ["gradient", "glass"]) {
            const plan = Ink.planFor(forest, lightBackground, material, lightInk);
            verify(plan.dark, material);
            verify(plan.flip, material);   // the theme's dark text is drawn light
            // A forest has bright patches: the dark fade is thickened until the light text reads over them.
            verify(plan.scrim >= Ink.scrimFloor && plan.scrim <= 0.85, material + " " + plan.scrim);
            verify(Ink.worst(forest, chosen.tint, plan.scrim, chosen.ink) >= 4.5, material);
        }
        // A wallpaper that is simply dark needs nothing more than the dark scheme itself.
        const plan = Ink.planFor(night, lightBackground, "gradient", lightInk);
        verify(plan.dark && plan.flip);
        compare(plan.scrim, 0);
        // With "No effect" there is no fade at all, and a forest is still too busy for light text alone.
        verify(Ink.planFor(forest, lightBackground, "none", lightInk).scrim > 0);
    }
    function test_a_dark_theme_is_untouched_by_the_scheme() {
        for (const strip of [forest, night, paleSky, skyAndFrame]) {
            const chosen = Ink.scheme(strip, black, white);
            verify(!chosen.dark);
            const plan = Ink.planFor(strip, black, "gradient", white);
            const direct = Ink.plan(strip, black, "gradient", white);
            compare(plan.flip, direct.flip);
            compare(plan.scrim, direct.scrim);
            verify(!plan.dark);
        }
    }
    function test_an_unknown_wallpaper_keeps_the_theme_scheme() {
        for (const strip of [null, undefined, {mean: -1, low: -1, high: -1}])
            compare(JSON.stringify(Ink.planFor(strip, lightBackground, "gradient", lightInk)), '{"dark":false,"flip":false,"scrim":0}');
    }
    function test_contrast_ratio() {
        compare(Ink.contrast(1, 0), 21);
        compare(Ink.contrast(0.3, 0.3), 1);
    }
}
