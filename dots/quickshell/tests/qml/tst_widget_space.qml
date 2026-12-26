import QtQuick
import QtTest
import "../../core/WidgetSpace.js" as Space

TestCase {
    name: "WidgetSpace"
    function test_a_widget_takes_its_nearest_side() {
        compare(Space.columns([{x: 1604, y: 20, w: 292, h: 200}], 1920), [0, 316]);
        compare(Space.columns([{x: 24, y: 700, w: 292, h: 200}], 1920), [316, 0]);
        compare(Space.columns([{x: 1050.5, y: 20, w: 291.5, h: 200}], 1366), [0, 316]);
        // In the middle, or too wide for the monitor, it takes none.
        compare(Space.columns([{x: 814, y: 20, w: 292, h: 200}], 1920), [0, 0]);
        compare(Space.columns([{x: 24, y: 20, w: 600, h: 200}], 1366), [0, 0]);
        for (const none of [[null, 1920], [[], 1920], [[{x: 0, y: 0, w: 0, h: 0}], 1920], [[{x: 0, y: 0, w: 10, h: 10}], 0]])
            compare(Space.columns(none[0], none[1]), [0, 0]);
    }
    function test_several_widgets_take_the_widest_of_each_side() {
        const right = {x: 1604, y: 20, w: 292, h: 200}, wide = {x: 1550, y: 300, w: 346, h: 200}, left = {x: 24, y: 20, w: 292, h: 200};
        compare(Space.columns([right, wide], 1920), [0, 370]);
        compare(Space.columns([right, wide, left], 1920), [316, 370]);
        // Both sides of a small monitor would leave too little: the wider one.
        compare(Space.columns([{x: 24, y: 20, w: 330, h: 200}, {x: 960, y: 20, w: 382, h: 200}], 1366), [0, 406]);
    }
    function test_what_hyprland_gets_and_returns() {
        compare(Space.lua({}), "{}");
        compare(Space.lua({"eDP-1": [0, 316], "A": [20, 0]}), '{["A"]={20,0},["eDP-1"]={0,316}}');
        compare(Space.modes("beside 1\ndwindle K:extra\nmaster my space\n"), {"1": "beside", "K:extra": "dwindle", "my space": "master"});
        compare(Space.modes(""), {});
    }
}
