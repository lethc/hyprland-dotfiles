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
    function test_shared_multiword_search() {
        verify(Overview.matches("ZEN 10", ["Zen Browser", "Espacio 10", "Documentos"]));
        verify(!Overview.matches("zen 2", ["Zen Browser", "Espacio 10"]));
        verify(Overview.matches("", []));
    }
}
