import QtQuick
import QtTest
import "../../services/StageLogic.js" as Stage

TestCase {
    name: "StageLogic"

    function test_modes() {
        compare(Stage.mode({}, "HDMI-A-1", 1920), "fixed");
        compare(Stage.mode({}, "eDP-1", 1920), "auto");
        compare(Stage.mode(undefined, "DP-2", 1366), "auto");
        compare(Stage.mode({"eDP-1": "off"}, "eDP-1", 1366), "off");
        compare(Stage.mode({"eDP-1": "nonsense"}, "eDP-1", 1366), "auto");
    }
    function test_only_the_other_workspaces_of_the_monitor() {
        const entries = [["10", "A"], ["2", "A"], ["2", "A"], ["1", "A"], ["3", "B"], ["special:notes", "A"], ["L:extraOne", "A"], ["", "A"]]
            .map(e => ({workspace: e[0], monitor: e[1], pinned: false})).concat({workspace: "7", monitor: "A", pinned: true});
        compare(Stage.stages(entries, "A", "1"), ["2", "10", "L:extraOne"]);
        compare(Stage.stages(entries, "B", "3"), []);
    }
    function test_next_empty() {
        const homes = {"1": "A", "2": "A", "3": "A", "K:extra": "B", "L:one": "B"};
        const both = ["A", "B"];
        compare(Stage.nextEmpty(["1"], homes, "A", both), "2");
        compare(Stage.nextEmpty(["K:extra"], homes, "B", both), "L:one");
        // None of its own is left: a number that belongs to nobody.
        compare(Stage.nextEmpty(["K:extra", "L:one"], homes, "B", both), "4");
        // The other monitor is gone: its workspaces open here.
        compare(Stage.nextEmpty(["K:extra"], homes, "B", ["B"]), "L:one");
        compare(Stage.nextEmpty(["K:extra", "L:one", "1"], homes, "B", ["B"]), "2");
        const all = Array.from({length: 10}, (_, i) => String(i + 1));
        compare(Stage.nextEmpty(all, {}, "A", ["A"]), "");
    }
    function test_layout_is_centred_and_always_fits() {
        const few = Stage.layout(2, 36, 1068, 96, true);
        compare(few.cards.map(c => c.height), [96, 96]);
        compare(few.cards[0].y - 36, 1068 - few.plus.y - few.plus.height);
        for (const count of [0, 1, 7, 13]) {
            const places = Stage.layout(count, 36, 744, 96, true), all = places.cards.concat(places.plus);
            verify(all[0].y >= 35 && all[all.length - 1].y + all[all.length - 1].height <= 745, count);
            for (let i = 1; i < all.length; ++i)
                verify(all[i].y >= all[i - 1].y + all[i - 1].height + 11);
        }
        compare(Stage.layout(0, 0, 100, 96, false), {cards: [], plus: null});
    }
    function test_what_is_under_the_pointer() {
        const places = Stage.layout(3, 36, 1068, 96, true);
        places.cards.forEach((card, i) => compare(Stage.hit(places, card.y + 40), i));
        compare(Stage.hit(places, places.plus.y + 5), 3);
        compare(Stage.hit(places, places.cards[1].y - 2), 1);
        compare(Stage.hit(places, 40), -1);
        compare(Stage.hit(Stage.layout(0, 0, 100, 96, false), 50), -1);
    }
    function test_windows_keep_their_places_or_pile_up() {
        const halves = Stage.previews([{x: 0, y: 0, width: 800, height: 900}, {x: 800, y: 0, width: 800, height: 900}], 120, 80);
        compare(halves[0].width, halves[1].width);
        fuzzyCompare(halves[1].x, halves[0].x + halves[0].width, .01);
        // The one in front hides the other: both can still be told apart.
        const pile = Stage.previews([{x: 0, y: 0, width: 1600, height: 900}, {x: 100, y: 100, width: 800, height: 500}], 120, 80);
        verify(pile[1].x + pile[1].width > pile[0].x + pile[0].width && pile[1].y < pile[0].y);
        for (const box of halves.concat(pile))
            verify(box.x >= -.01 && box.y >= -.01 && box.x + box.width <= 120.01 && box.y + box.height <= 80.01);
        compare(Stage.previews([], 120, 80), []);
        compare(Stage.previews([null], 120, 80).length, 1);
    }
    function test_tilt_keeps_the_centre_and_brings_the_outer_side_closer() {
        const m = Stage.tilt(26, 60, 35);
        const at = (x, y) => { const w = m[12] * x + m[15]; return {x: (m[0] * x + m[3]) / w, y: (m[4] * x + m[5] * y + m[7]) / w}; };
        fuzzyCompare(at(60, 35).x, 60, .001);
        fuzzyCompare(at(60, 35).y, 35, .001);
        verify(at(0, 70).y - at(0, 0).y > 70 && at(120, 70).y - at(120, 0).y < 70);
        compare(Stage.tilt(0, 60, 35).map(v => Math.round(v * 1000) / 1000 + 0), [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    }
    function test_commands() {
        compare(Stage.goCode("A", "", "3"), 'hl.dispatch(hl.dsp.focus({monitor="A"})); hl.dispatch(hl.dsp.focus({workspace=3}))');
        verify(Stage.goCode("A", "special:notes", "K:extra").includes('toggle_special("notes")')
            && Stage.goCode("A", "", "K:extra").endsWith('{workspace="name:K:extra"}))'));
        const window = {address: "0xabc", expectedPid: 7, stableId: 9};
        compare(Stage.sendCode(window, "2"), 'return require("config.stage_strip").send({address="0xabc",pid=7,stable=9,workspace=2})');
        compare(Stage.sendCode({address: "0xabc\"", expectedPid: 7, stableId: 9}, "2"), "return ''");
        compare(Stage.sendCode(window, "special:notes"), "return ''");
        compare(Stage.spaceCode({B: [0, 150], A: [150, 0]}), 'return require("config.stage_strip").update({["A"]={150,0},["B"]={0,150}})');
        compare(Stage.spaceCode({}), 'return require("config.stage_strip").update({})');
    }
}
