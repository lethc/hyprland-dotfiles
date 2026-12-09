import QtQuick
import QtTest
import "../../core/BluetoothLogic.js" as Logic

TestCase {
    name: "BluetoothLogic"
    function tr(spanish, english) { return english; }
    function test_tile_icons_follow_the_summary() {
        compare(Logic.icon("off"), "bluetooth_disabled");
        compare(Logic.icon("idle"), "bluetooth");
        compare(Logic.icon("connected"), "bluetooth_connected");
        compare(Logic.icon("problem"), "bluetooth_searching");
        compare(Logic.icon("unknown"), "bluetooth");
    }
    function test_every_state_has_its_own_text() {
        const states = ["ready", "call-profile", "no-audio", "profile-off", "not-default", "connected", "disconnected"];
        const texts = states.map(state => Logic.stateText(state, tr));
        compare(new Set(texts).size, states.length);
        verify(Logic.stateText("no-audio", tr).includes("no audio"));
    }
    function test_the_button_says_what_it_will_do() {
        compare(Logic.actionText({state: "disconnected"}, tr), "Connect");
        compare(Logic.actionText({state: "call-profile"}, tr), "Use music");
        compare(Logic.actionText({state: "no-audio"}, tr), "Repair audio");
    }
    function test_results_are_explained() {
        compare(Logic.resultText(null, tr), "");
        compare(Logic.resultText({action: "repair", ok: true}, tr), "Audio repaired");
        verify(Logic.resultText({action: "repair", ok: false, reason: "connect"}, tr).startsWith("Could not connect"));
        verify(Logic.resultText({action: "repair", ok: false, reason: "no-audio"}, tr).startsWith("Still no audio"));
        compare(Logic.resultText({action: "connect", ok: true}, tr), "");
        verify(Logic.resultText({action: "connect", ok: false}, tr).includes("failed"));
    }
    function test_tooltip_lists_connected_devices_with_battery() {
        verify(Logic.tooltip({powered: false, devices: []}, tr).startsWith("Bluetooth off"));
        verify(Logic.tooltip({powered: true, devices: [{name: "Mouse", connected: false}]}, tr).includes("No devices connected"));
        const text = Logic.tooltip({powered: true, devices: [{name: "Q20i", connected: true, state: "no-audio", battery: 40}, {name: "Other", connected: false}]}, tr);
        verify(text.startsWith("Q20i · Connected, but no audio"));
        verify(text.endsWith("· 40%"));
        verify(!text.includes("Other"));
    }
}
