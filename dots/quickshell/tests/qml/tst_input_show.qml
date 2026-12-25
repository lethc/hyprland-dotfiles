pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/InputShowLogic.js" as Show

TestCase {
    name: "InputShowLogic"
    function after(events) { return events.reduce((pills, event) => Show.add(pills, event), []) }
    function text(events) { return after(events).map(pill => Show.caps(pill, false).join("+") + (pill.count > 1 ? "×" + pill.count : "")) }
    function write(words) { return Array.from(words).map(letter => ({text: letter})) }
    readonly property var back: ({key: "BackSpace", mods: []})

    function test_letters_join_and_can_be_corrected() {
        compare(text(write("hola ñ")), ["hola ñ"]);
        compare(text(write("ab").concat(back)), ["a"]);
        compare(text(write("a").concat(back, back)), ["⌫"]);
        compare(text(write("x".repeat(40)))[0].length, 28);
        compare(text(write("  ")), ["Espacio×2"]);
    }
    function test_repeated_ones_count_and_the_oldest_go() {
        const copy = {key: "c", mods: ["ctrl"]}, click = button => ({click: button, mods: []});
        compare(text([copy, copy, click("left"), click("left"), click("right")]), ["Ctrl+C×2", "Clic izquierdo×2", "Clic derecho"]);
        compare(text(["Up", "Down", "Left", "Right", "Tab"].map(key => ({key: key, mods: []}))), ["↓", "←", "→", "Tab"]);
        const ids = after([copy, click("left"), copy]).map(pill => pill.id);
        compare(new Set(ids).size, 3);
    }
    function test_what_does_not_show() {
        compare(text(write("clave").concat({hide: true})), []);
        compare(text([{key: "r", mods: ["super", "shift"]}]), []);
        compare(text([{key: "r", mods: ["super"]}]), ["Super+R"]);
        compare(text([{key: "", mods: ["super"]}]), ["Super"]);
    }
    function test_names() {
        compare([Show.name("Prior", false), Show.name("Prior", true), Show.name("F5", false), Show.name("XF86Favorites", false), Show.name("constructor", false)],
            ["Re Pág", "Page Up", "F5", "Favorites", "constructor"]);
    }
    function test_the_recorded_part_of_each_screen() {
        const laptop = {name: "eDP-1", x: 1120, y: 1080, width: 1366, height: 768}, external = {name: "HDMI-A-1", x: 0, y: 0, width: 1920, height: 1080};
        compare(Show.area(laptop, "eDP-1", ""), {x: 0, y: 0, width: 1366, height: 768}); compare(Show.area(external, "eDP-1", ""), null);
        compare(Show.area(laptop, "HDMI-A-1", "300x200+1200+1180"), {x: 80, y: 100, width: 300, height: 200});
        compare(Show.area(external, "HDMI-A-1", "300x200+1200+1180"), null);
        const area = Show.area(external, "", "300x200+1800+1000"); compare(area, {x: 1800, y: 1000, width: 120, height: 80});
        verify(Show.inside(area, 1800, 1000)); verify(!Show.inside(area, 1799, 1000)); verify(!Show.inside(null, 1, 1));
    }
}
