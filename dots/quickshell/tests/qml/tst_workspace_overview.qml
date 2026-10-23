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
    function test_two_monitor_categories_ignore_previous_location() {
        const rows = Overview.workspaces([{name: "1", monitor: "eDP-1"}, {name: "L:extraOne", monitor: "HDMI-A-1"}, {name: "special:notes", monitor: "HDMI-A-1"}], []);
        const groups = Overview.groups(rows, ["eDP-1", "HDMI-A-1"]);
        compare(groups.length, 2);
        compare(groups[0].name, "HDMI-A-1");
        compare(groups[0].workspaces.map(row => row.name), ["1","2","3","4","5","6","7","8","9","10"]);
        compare(groups[1].name, "eDP-1");
        compare(groups[1].workspaces.map(row => row.name), ["L:extraOne", "special:notes"]);
    }
    function test_unplug_combines_and_replug_separates() {
        const rows = Overview.workspaces([{name: "L:extraOne"}], []);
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
