pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../core/BarDefaultsReport.js" as Report
TestCase {
    name: "BarDefaultsReport"
    function rowsById(groups) {
        const rows = {};
        groups.forEach(group => group.rows.forEach(item => rows[item.id] = item));
        return rows;
    }
    function test_fresh_install_has_no_changes() {
        const groups = Report.report({}, false, []);
        compare(Report.changedCount(groups), 0);
        const rows = rowsById(groups);
        compare(rows.barMaterial.defaultValue, "Estándar");
        compare(rows.workspaceNameBold.defaultValue, "Sí");
        compare(rows.clockShowSeconds.defaultValue, "No");
        compare(rows["control:clock"].defaultValue, "Solo en la barra");
        compare(rows["control:network"].defaultValue, "Barra y panel");
        verify(!rows["control:bluetooth"], "controls never in the bar are left out");
    }
    function test_changes_name_the_current_option() {
        const groups = Report.report({
            appearance: {barMaterial: "clear", workspaceNameItalic: true, webSearchEngine: "y", clock24Hour: true},
            controls: {controls: {vpn: {location: "gallery"}, bluetooth: {location: "bar"}}},
            layout: {order: ["clock", "sunset"], leftOrder: []}
        }, true, [{value: "g", label: "Google"}, {value: "y", label: "YouTube"}]);
        const rows = rowsById(groups);
        verify(rows.barMaterial.changed); compare(rows.barMaterial.currentValue, "Transparent without blur");
        verify(rows.workspaceNameItalic.changed); compare(rows.workspaceNameItalic.currentValue, "Yes");
        compare(rows.webSearchEngine.defaultValue, "Google"); compare(rows.webSearchEngine.currentValue, "YouTube");
        verify(rows.clock24Hour.changed);
        verify(rows["control:vpn"].changed); compare(rows["control:vpn"].currentValue, "Hidden (gallery)");
        verify(rows["control:bluetooth"].changed); compare(rows["control:bluetooth"].currentValue, "Bar only");
        verify(rows["order:right"].changed); verify(!rows["order:left"].changed);
        compare(Report.changedCount(groups), 7);
    }
    function test_tray_icons_and_missing_controls_do_not_count_as_reordering() {
        const rows = rowsById(Report.report({layout: {order: ["tray:a", "sunset", "tray:b", "vpn", "clock"]}}, false, []));
        verify(!rows["order:right"].changed);
    }
    function test_per_monitor_overrides_are_reported() {
        const rows = rowsById(Report.report({controls: {monitorBars: {"eDP-1": ["clock"]}}, layout: {monitorOrders: {"eDP-1": {order: []}}}}, false, []));
        compare(rows["control:monitors"].currentValue, "Propios en eDP-1");
        compare(rows["order:monitors"].currentValue, "Propio en eDP-1");
    }
}
