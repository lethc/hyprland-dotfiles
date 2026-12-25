import QtQuick
import QtTest
import "../../core/WorkspaceMap.js" as Plan
import "../../core/TaskbarFit.js" as Fit
import "../../core/BarIslands.js" as Islands
import "../../core/ClockFormat.js" as Clock

TestCase {
    name: "WorkspaceMap"
    readonly property var screen: ({x: 1120, y: 1080, width: 1366, height: 768, scale: 1, transform: 0, reserved: [0, 24, 0, 0]})
    readonly property var box: Plan.area(screen)

    function win(address, at, size, extra) {
        return Object.assign({address: address, at: at, size: size, order: 5}, extra || {});
    }
    function plan(windows) {
        return Plan.pieces(windows, box, 28, 12);
    }
    function test_the_area_leaves_out_the_bar() {
        compare(box, {x: 1120, y: 1104, width: 1366, height: 744});
        compare(Plan.area({x: 0, y: 0, width: 2560, height: 1440, scale: 2, transform: 1, reserved: [0, 24, 0, 60]}), {x: 0, y: 24, width: 720, height: 1196});
        compare(Plan.area(null), null); compare(Plan.pieces([win("0xa", [0, 0], [9, 9])], null, 28, 12), []);
    }
    function test_tiled_windows_have_a_pixel_between_them() {
        const p = plan([win("0xa", [1120, 1104], [683, 744], {active: true}), win("0xb", [1803, 1104], [683, 372]), win("0xc", [1803, 1476], [683, 372])]);
        compare(p.map(w => [w.x, w.y, w.width, w.height]), [[0, 0, 13, 12], [14, 0, 14, 5], [14, 6, 14, 6]]);
        compare(p.map(w => w.active), [true, false, false]); verify(!p.some(w => w.over));
    }
    function test_covered_windows_show_as_a_stack() {
        const full = [[1120, 1104], [1366, 744]];
        const p = plan([win("0xa", ...full, {order: 0}), win("0xb", ...full, {order: 1}), win("0xc", ...full, {order: 2}), win("0xd", ...full, {order: 3})]);
        compare(p.map(w => w.address), ["0xa", "0xb", "0xc"]);
        compare(p.map(w => [w.x, w.y, w.width, w.height]), [[0, 4, 28, 8], [2, 2, 24, 1], [4, 0, 20, 1]]);
        // A cascade steps less than what can be drawn: a stack too.
        compare(plan([win("0xa", [1257, 1201], [1092, 582], {floating: true, order: 1}), win("0xb", [1296, 1240], [1092, 582], {floating: true, order: 0})]).filter(w => w.height === 1).map(w => w.address), ["0xa"]);
    }
    function test_the_outer_corners_follow_the_capsule() {
        const corners = windows => plan(windows).map(p => Plan.corners(p, 28, 12, 6, 3));
        compare(corners([win("0xa", [1120, 1104], [1366, 744])]), [[6, 6, 6, 6]]);
        compare(corners([win("0xa", [1120, 1104], [683, 744]), win("0xb", [1803, 1104], [683, 744])]), [[6, 3, 3, 6], [3, 6, 6, 3]]);
        // The one in the middle touches no end; a line of a stack is as round as it can be.
        compare(corners([win("0xa", [1120, 1104], [455, 744]), win("0xb", [1575, 1104], [455, 744]), win("0xc", [2030, 1104], [456, 744])])[1], [3, 3, 3, 3]);
        compare(corners([win("0xa", [1120, 1104], [1366, 744], {order: 0}), win("0xb", [1120, 1104], [1366, 744], {order: 1})]), [[4, 4, 5, 5], [.5, .5, .5, .5]]);
        // The islands keep their squarer tiles.
        compare(Plan.corners(plan([win("0xa", [1120, 1104], [1366, 744])])[0], 28, 12, 3, 3), [3, 3, 3, 3]); compare(Plan.corners(null, 28, 12, 6, 3), [0, 0, 0, 0]);
    }
    function test_a_floating_window_is_over_the_tiled_ones() {
        const p = plan([win("0xa", [1120, 1104], [1366, 744], {order: 0}), win("0xb", [1400, 1265], [600, 350], {floating: true, order: 9})]);
        verify(p[1].z > p[0].z); verify(p[1].over); verify(!p[0].over);
        compare(Plan.pieceAt(p, p[1].x + 2, p[1].y + 2).address, "0xb"); compare(Plan.pieceAt(p, 1, 11).address, "0xa");
        compare(Plan.pieceAt(p, 60, 5), null);
    }
    function test_windows_out_of_the_screen_and_without_data() {
        const p = plan([win("0xa", [9000, 1104], [600, 744]), win("0xb", undefined, undefined), win("0xc", [1120, 1104], [600, 744], {hidden: true})]);
        compare(p.map(w => [w.address, w.x, w.width]), [["0xa", 26, 2]]);
    }
    function test_islands_follow_the_order_of_the_bar() {
        const keys = ["vpn", "ram", "volume", "network-speed", "clock"];
        compare(Islands.gather(keys), ["ram", "network-speed", "vpn", "volume", "clock"]);
        // The clock splits the bar: nothing jumps over it.
        compare(Islands.gather(["vpn", "ram", "clock", "volume", "cpu"]), ["ram", "vpn", "clock", "cpu", "volume"]);
        compare(Islands.islands(keys).map(i => i.first + ".." + i.last), ["vpn..vpn", "ram..ram", "volume..volume", "network-speed..network-speed"]);
        compare(Islands.islands(["left:arch", "left:workspaces", "left:applications", "left:menu"]), [{kind: "spaces", first: "left:arch", last: "left:workspaces"}]);
        const g = Islands.gather(keys);
        compare(g.map(k => Islands.lead(g, k, 6, false)), [6, 0, 8, 0, 0]); compare(g.map(k => Islands.trail(g, k)), [0, 6, 0, 6, 0]);
        compare(Islands.lead(["ram", "disk"], "disk", 6, true), -4); compare(Islands.lead(["cpu", "network-speed"], "network-speed", 6, true), 0);
        compare(Islands.lead(keys, "missing", 6, true), 0);
    }
    function test_one_name_at_most() {
        compare(Fit.fit([80, 80], 1, 500, true).mode, "active"); compare(Fit.fit([80, 80], 1, 500, false).mode, "names");
        compare(Fit.fit([80], -1, 500, true).mode, "names"); compare(Fit.fit([80, 80], -1, 500, true).mode, "icons");
    }
    function test_the_clock_in_pieces() {
        const date = new Date(2026, 11, 23, 7, 5), es = Qt.locale("es_PE");
        const p = Clock.pieces(date, es, {clock24Hour: true});
        compare(p.map(x => x.time), [false, true]); compare(p[1].text, "07:05"); verify(!p[0].text.includes("07:05"));
        compare(Clock.pieces(date, es, {clock24Hour: true, clockOrder: "time-date"})[0].text, "07:05");
        compare(Clock.pieces(date, es, {clockShowTime: false}).length, 1);
    }
}
