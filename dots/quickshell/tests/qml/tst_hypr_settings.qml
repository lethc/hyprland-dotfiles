pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../core/HyprSettingsLogic.js" as Logic

TestCase {
    name: "HyprSettingsLogic"
    readonly property var schema: ({options: [
        {key: "decoration.rounding", type: "int", min: 0, max: 24, default: 12},
        {key: "decoration.active_opacity", type: "float", min: 0.5, max: 1, default: 1},
        {key: "decoration.blur.enabled", type: "bool", default: true},
        {key: "general.layout", type: "choice", default: "scrolling", options: [{value: "scrolling"}, {value: "dwindle"}]},
        {key: "input.follow_mouse", type: "choice", default: 2, options: [{value: 0}, {value: 2}]}
    ]})
    function test_validation_rejects_wrong_types_and_ranges() {
        const o = k => Logic.option(schema, k);
        compare(Logic.validate(o("decoration.rounding"), 8), 8);
        compare(Logic.validate(o("decoration.rounding"), 8.5), undefined);
        compare(Logic.validate(o("decoration.rounding"), 30), undefined);
        compare(Logic.validate(o("decoration.rounding"), "8"), undefined);
        compare(Logic.validate(o("decoration.active_opacity"), 0.85000001), 0.85);
        compare(Logic.validate(o("decoration.blur.enabled"), false), false);
        compare(Logic.validate(o("decoration.blur.enabled"), 0), undefined);
        compare(Logic.validate(o("general.layout"), "master"), undefined);
        compare(Logic.validate(o("input.follow_mouse"), 0), 0);
        compare(Logic.validate(null, 1), undefined);
    }
    function test_config_lua_nests_keys_and_escapes() {
        compare(Logic.configLua("decoration.blur.enabled", false), "hl.config({decoration = {blur = {enabled = false}}})");
        compare(Logic.configLua("general.layout", "dwindle"), 'hl.config({general = {layout = "dwindle"}})');
        compare(Logic.configLua("input.touchpad.odd-key", true), 'hl.config({input = {touchpad = {["odd-key"] = true}}})');
        compare(Logic.configLua("general.layout", 'x"); os.execute("rm'), "");
        compare(Logic.configLua("Bad Key", 1), "");
    }
    function test_monitor_spec_keeps_position_and_validates_patch() {
        const m = {name: "HDMI-A-1", width: 1920, height: 1080, refreshRate: 60, x: 0, y: 0, scale: 1, transform: 0};
        const spec = Logic.monitorSpec(m, {mode: "1920x1080@100.00", scale: 1.25});
        compare(spec.mode, "1920x1080@100.00");
        compare(spec.position, "0x0");
        compare(spec.scale, 1.25);
        compare(Logic.monitorSpec(m, {mode: "bad", scale: 9, transform: 9}).mode, "1920x1080@60");
        compare(Logic.monitorLua(spec), 'hl.monitor({output = "HDMI-A-1", mode = "1920x1080@100.00", position = "0x0", scale = 1.25, transform = 0})');
        compare(Logic.monitorLua(Object.assign({}, spec, {output: 'x"})'})), "");
    }
    function test_current_prefers_saved_then_live_then_default() {
        const o = Logic.option(schema, "decoration.rounding");
        compare(Logic.current(o, {"decoration.rounding": 4}, {"decoration.rounding": 10}), 4);
        compare(Logic.current(o, {"decoration.rounding": 99}, {"decoration.rounding": 10}), 10);
        compare(Logic.current(o, {}, {}), 12);
        compare(Logic.current(o, {}, {}, 6), 6);
        compare(Logic.modeLabel("1920x1080@99.94"), "1920 × 1080 · 100 Hz");
    }
}
