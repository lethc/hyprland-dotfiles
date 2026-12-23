pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../panels/WorkspaceOverview.js" as Overview
TestCase {
    name: "WorkspaceOverview"
    function test_numeric_order_and_empty_destinations() {
        const rows = Overview.workspaces([{name: "10", monitor: "a"}, {name: "2", monitor: "a"}], []);
        compare(rows.slice(0, 10).map(row => row.name), ["1","2","3","4","5","6","7","8","9","10"]);
        compare(rows[9].monitor, "a");
    }
    function test_windows_counts_and_parking_excluded() {
        const rows = Overview.workspaces([{name: "special:quickshell-dock"}], [{workspace: "2"}, {workspace: "2"}, {workspace: "K:extra"}, {workspace: "special:notes"}, {workspace: "special:quickshell-dock"}]);
        compare(rows.find(row => row.name === "2").count, 2);
        compare(rows.find(row => row.name === "K:extra").count, 1);
        compare(rows.find(row => row.name === "special:notes").label, "Notas");
        verify(!rows.some(row => row.name === "special:quickshell-dock"));
    }
    function test_odd_workspace_names() {
        const rows = Overview.workspaces([{name: "__proto__"}], [{workspace: "__proto__"}]);
        compare(rows.find(row => row.name === "__proto__").count, 1);
        compare(rows.find(row => row.name === "__proto__").label, "__proto__");
    }
    function names(groups) { return groups.map(group => [group.name].concat(group.workspaces.map(row => row.name)).join(" ")); }
    function test_each_workspace_is_under_the_monitor_it_is_on() {
        const open = [{name: "1", monitor: "HDMI-A-1"}, {name: "3", monitor: "eDP-1"}, {name: "special:notes", monitor: "eDP-1"}, {name: "special:notes-pair", monitor: "HDMI-A-1"}];
        const rows = Overview.workspaces(open, [{workspace: "1"}, {workspace: "3"}]);
        const homes = Overview.homes([{workspaceString: "1", monitor: "HDMI-A-1"}, {workspaceString: "4", monitor: "HDMI-A-1"}, {workspaceString: "name:K:extra", monitor: "eDP-1"}, {workspaceString: "5", monitor: "DP-9"}, {workspaceString: "6", monitor: "eDP-1", enabled: false}, {workspaceString: "special:notes"}]);
        const groups = Overview.groups(rows, ["HDMI-A-1", "eDP-1"], undefined, homes);
        compare(names(groups), ["HDMI-A-1 1 special:notes-pair", "eDP-1 3 special:notes", " 2 4 5 6 7 8 9 10"]);
        compare(groups[2].label, "Vacíos · se abren en el monitor en uso");
        compare(groups.map(group => group.empty), [false, false, true]);
        compare(names(Overview.groups(rows, ["eDP-1", "HDMI-A-1"]))[0], "eDP-1 3 special:notes");
        // Moved to the other monitor, whatever its rule says.
        open[0].monitor = "eDP-1";
        compare(names(Overview.groups(Overview.workspaces(open, []), ["HDMI-A-1", "eDP-1"], undefined, homes))[1], "eDP-1 1 3 special:notes");
    }
    function test_the_laptop_always_shows_its_extra_workspaces_and_the_unused_numbers_say_where_they_open() {
        const rules = ["1","2","3","4","5","6","7","8","9","10"].map(name => ({workspaceString: name, monitor: "HDMI-A-1"}))
            .concat(["K:extra", "L:extraOne", "M:extraTwo"].map(name => ({workspaceString: "name:" + name, monitor: "eDP-1"})), [{workspaceString: "special:notes", monitor: "eDP-1"}]);
        const homes = Overview.homes(rules);
        const rows = Overview.workspaces([{name: "1", monitor: "HDMI-A-1"}, {name: "K:extra", monitor: "eDP-1"}], [{workspace: "8"}], undefined, homes);
        const groups = Overview.groups(rows, ["HDMI-A-1", "eDP-1"], undefined, homes);
        compare(names(groups), ["HDMI-A-1 1 8", "eDP-1 K:extra L:extraOne M:extraTwo", " 2 3 4 5 6 7 9 10"]);
        compare(groups[2].label, "Vacíos · se abren en HDMI-A-1");
        // On its own the laptop has them all.
        const alone = Overview.groups(rows, ["eDP-1"], undefined, homes);
        compare(alone.length, 1); compare(alone[0].workspaces.length, 13);
        compare(Overview.groups(rows, ["DP-9", "eDP-1"], undefined, homes)[2].label, "Vacíos · se abren en el monitor en uso");
    }
    function test_a_window_is_never_among_the_empty_ones_and_empty_groups_are_left_out() {
        const rows = Overview.workspaces([], [{workspace: "7"}]);
        compare(names(Overview.groups(rows.filter(row => row.name === "7"), ["HDMI-A-1", "eDP-1"])), ["HDMI-A-1 7"]);
        compare(Overview.groups([], ["HDMI-A-1", "eDP-1"]), []); compare(Object.keys(Overview.homes(null)).length, 0);
    }
    function test_unplug_combines_and_replug_separates() {
        const rows = Overview.workspaces([{name: "L:extraOne", monitor: "eDP-1"}], []);
        const single = Overview.groups(rows, ["eDP-1"]);
        compare(single.length, 1);
        compare(single[0].name, "eDP-1");
        compare(single[0].workspaces.length, 11);
        compare(Overview.groups(rows, ["HDMI-A-1", "eDP-1"]).length, 2);
        const externalOnly = Overview.groups(rows, ["HDMI-A-1"]);
        compare(externalOnly.length, 1);
        compare(externalOnly[0].name, "HDMI-A-1");
        compare(externalOnly[0].workspaces.length, 11);
    }
    function win(x, y, width, height, floating, history) {
        return {lastIpcObject: {at: [x, y], size: [width, height], floating: !!floating, focusHistoryID: history}};
    }
    readonly property var screen: ({x: 0, y: 0, width: 1920, height: 1080})
    function layout(windows, more) { return Overview.previewLayout(windows, screen, 216, 86, more); }
    function apart(tiles) {
        return tiles.every((a, i) => tiles.every((b, j) => i === j || a.x + a.width <= b.x || b.x + b.width <= a.x || a.y + a.height <= b.y || b.y + b.height <= a.y));
    }
    function test_windows_that_cover_an_icon_go_in_a_grid() {
        // A cascade, and three of the same size.
        for (const windows of [[win(190, 120, 1536, 864, true), win(238, 168, 1536, 864, true), win(286, 207, 1536, 864, true)],
                               [win(0, 24, 1920, 1056, true), win(0, 24, 1920, 1056, true), win(0, 24, 1920, 1056, true)]]) {
            const tiles = layout(windows);
            verify(apart(tiles));
            compare(tiles.map(tile => tile.y), [0, 0, 0]);
            verify(tiles.every(tile => tile.width === tiles[0].width && tile.width >= 60 && tile.height === 86));
        }
        // A floating one in the middle of a tiled one.
        verify(apart(layout([win(0, 24, 1920, 1056), win(660, 340, 600, 400, true)])));
        for (const count of [4, 5, 6]) {
            const tiles = layout(Array.from({length: count}, () => win(200, 200, 1000, 700, true)));
            compare(tiles.length, count); verify(apart(tiles)); verify(tiles.every(tile => tile.height === 40));
        }
        // No geometry yet.
        verify(apart(layout([{}, {}])));
    }
    function test_windows_whose_icons_are_in_sight_keep_their_place() {
        const halves = layout([win(0, 24, 960, 1056), win(960, 24, 960, 1056)]);
        verify(halves[0].x < 5 && halves[1].x > 105 && halves[0].height < 86);
        // A small one in the corner of a large one stays there, above it whatever their order.
        const small = win(1400, 40, 480, 270, true), large = win(0, 24, 1920, 1056, true);
        for (const windows of [[small, large], [large, small]]) {
            const tiles = layout(windows), a = tiles[windows.indexOf(small)], b = tiles[windows.indexOf(large)];
            verify(a.z > b.z); verify(a.width < 60 && b.width > 200);
        }
        compare(layout([win(100, 100, 800, 600, true)]).length, 1);
        compare(layout([]), []);
    }
    function test_more_windows_add_a_cell_and_the_front_one_goes_first() {
        const tiles = layout([win(0, 24, 640, 500), win(640, 24, 640, 500)], true);
        compare(tiles.length, 3); verify(apart(tiles));
        const a = win(0, 0, 9, 9, true, 4), b = win(0, 0, 9, 9, true, 0), c = win(0, 0, 9, 9, true, 2), unknown = {}, never = win(0, 0, 9, 9, true, -1);
        const sorted = Overview.frontFirst([unknown, a, never, b, c]);
        verify(sorted[0] === b && sorted[1] === c && sorted[2] === a && sorted[3] === unknown && sorted[4] === never);
    }
    function test_shared_multiword_search() {
        verify(Overview.matches("ZEN 10", ["Zen Browser", "Espacio 10", "Documentos"]));
        verify(!Overview.matches("zen 2", ["Zen Browser", "Espacio 10"]));
        verify(Overview.matches("", []));
    }
}
