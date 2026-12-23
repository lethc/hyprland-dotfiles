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
        const groups = Report.report({}, false);
        compare(Report.changedCount(groups), 0);
        const rows = rowsById(groups);
        compare(rows.barMaterial.defaultValue, "Degradado"); compare(rows.barMaterial.edit.value, "gradient");
        verify(rowsById(Report.report({appearance: {barMaterial: "glass"}}, false)).barMaterial.changed); verify(!rowsById(Report.report({appearance: {barMaterial: "gradient"}}, false)).barMaterial.changed);
        compare(rows.barTheme.defaultValue, "Clásica"); compare(rows.barTheme.edit.options.map(o => o.value), ["glass", "islands", "mix"]);
        compare(rowsById(Report.report({appearance: {barTheme: "mix"}}, false)).barTheme.currentValue, "Mezcla"); verify(!rowsById(Report.report({appearance: {barTheme: "?"}}, false)).barTheme.changed);
        compare(rows.workspaceNameBold.defaultValue, "Sí");
        compare(rows.workspaceNameOutline.defaultValue, "No");
        compare(rows["control:clock"].defaultValue, "Solo en la barra");
        compare(rows["control:network"].defaultValue, "Barra y panel");
        compare(rows["control:bluetooth"].defaultValue, "Solo en la barra");
        verify(!rows["control:power"], "controls never in the bar are left out");
    }
    function test_changes_name_the_current_option() {
        const groups = Report.report({
            appearance: {barMaterial: "none", workspaceNameItalic: true},
            controls: {controls: {vpn: {location: "gallery"}, power: {location: "bar"}}},
            layout: {order: ["clock", "sunset"], leftOrder: []}
        }, true);
        const rows = rowsById(groups);
        verify(rows.barMaterial.changed); compare(rows.barMaterial.currentValue, "No effect");
        verify(rows.workspaceNameItalic.changed); compare(rows.workspaceNameItalic.currentValue, "Yes");
        verify(rows["control:vpn"].changed); compare(rows["control:vpn"].currentValue, "Hidden (gallery)");
        verify(rows["control:power"].changed); compare(rows["control:power"].currentValue, "Bar only");
        verify(rows["order:right"].changed); verify(!rows["order:left"].changed);
        compare(Report.changedCount(groups), 5);
    }
    function test_rows_describe_how_to_edit_them() {
        const rows = rowsById(Report.report({appearance: {barMaterial: "none", workspaceNameBold: false},
            controls: {monitorBars: {"eDP-1": []}}}, false));
        compare(rows.barMaterial.edit.target, "appearance"); compare(rows.barMaterial.edit.type, "choice");
        compare(rows.barMaterial.edit.value, "none"); compare(rows.barMaterial.edit.defaultRaw, "gradient");
        compare(rows.barMaterial.edit.options.map(o => o.value), ["glass", "gradient", "none"]);
        compare(rowsById(Report.report({appearance: {barMaterial: "gradient"}}, false)).barMaterial.edit.value, "gradient");
        // What an older version saved for the see-through bar is the same choice as now.
        compare(rowsById(Report.report({appearance: {barMaterial: "clear"}}, false)).barMaterial.edit.value, "none");
        compare(rowsById(Report.report({appearance: {barMaterial: "transparent"}}, false)).barMaterial.edit.value, "glass");
        compare(rowsById(Report.report({appearance: {barMaterial: "standard"}}, false)).barMaterial.edit.value, "glass");
        compare(rows.workspaceNameBold.edit.type, "toggle"); compare(rows.workspaceNameBold.edit.value, false); compare(rows.workspaceNameBold.edit.defaultRaw, true);
        compare(rows["control:clock"].edit.target, "control"); compare(rows["control:clock"].edit.key, "clock"); compare(rows["control:clock"].edit.defaultRaw, "bar");
        compare(rows["order:left"].edit.type, "reset"); compare(rows["order:left"].edit.key, "leftOrder");
        compare(rows["control:monitors"].edit.outputs, ["eDP-1"]);
    }
    function test_blocked_values_are_flagged_and_say_why() {
        const blocked = {barMaterial: ["none"]};
        const options = rowsById(Report.report({appearance: {barMaterial: "glass"}, blocked: blocked}, false)).barMaterial.edit.options;
        compare(options.map(o => o.blocked), [false, false, true]);
        verify(options[2].label.startsWith("Sin efecto") && options[2].label.indexOf("no disponible") > 0);
        verify(!options[0].label.includes("no disponible"));
        const english = rowsById(Report.report({appearance: {}, blocked: blocked}, true)).barMaterial.edit.options;
        verify(english[2].label.endsWith("unavailable on this wallpaper"));
        // Nothing blocked unless asked: the same report as before.
        const plain = rowsById(Report.report({appearance: {}}, false)).barMaterial.edit.options;
        compare(plain.map(o => o.blocked), [false, false, false]);
        compare(plain[0].label, "Cristal");
        compare(plain[1].label, "Degradado");
        compare(plain[2].label, "Sin efecto");
    }
    function test_what_has_its_own_page_is_left_out() {
        const groups = Report.report({appearance: {clock24Hour: true, webSearchEngine: "y"}}, false);
        compare(groups.map(group => group.id), ["bar", "arch", "workspace-name", "stats", "updates", "controls", "order"]);
        compare(Report.changedCount(groups), 0);
    }
    function test_tray_icons_and_missing_controls_do_not_count_as_reordering() {
        const rows = rowsById(Report.report({layout: {order: ["tray:a", "sunset", "tray:b", "vpn", "clock"]}}, false));
        verify(!rows["order:right"].changed);
    }
    function test_the_name_has_a_look_only_where_it_is_shown() {
        const ids = state => Report.report(state, false).find(group => group.id === "workspace-name").rows.map(item => item.id);
        compare(ids({skyline: true}), ["workspaceNameShown"]);
        compare(ids({skyline: true, appearance: {workspaceNameShown: true}}).length, 5);
        compare(ids({skyline: false}).length, 5);
    }
    function test_order_group_restores_every_order_at_once() {
        const group = layout => Report.report({layout: layout}, false).find(item => item.id === "order");
        compare(group({}).reset, null);
        const reset = group({leftOrder: ["left:menu", "left:arch"], monitorOrders: {"eDP-1": {order: []}}}).reset;
        compare(reset.target, "orders"); compare(reset.outputs, ["eDP-1"]);
        const i3 = group({i3Order: ["i3:a"]});
        compare(i3.reset.outputs, []); verify(i3.rows.some(item => item.id === "order:i3" && item.edit.key === "i3Order"));
    }
    function test_per_monitor_overrides_are_reported() {
        const rows = rowsById(Report.report({controls: {monitorBars: {"eDP-1": ["clock"]}}, layout: {monitorOrders: {"eDP-1": {order: []}}}}, false));
        compare(rows["control:monitors"].currentValue, "Propios en eDP-1");
        compare(rows["order:monitors"].currentValue, "Propio en eDP-1");
    }
}
