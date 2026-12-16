import QtQuick
import QtTest
import "../../core/BarOrder.js" as Order
import "../../core/BarDefaults.js" as Defaults
TestCase {
    name: "BarOrder"
    function test_reference_left_order_and_separator() {
        compare(Defaults.left, ["left:arch", "left:workspaces", "left:workspace-name", "left:todos", "left:notes", "left:extra-specials", "left:layout", "left:separator", "left:applications", "left:menu"]);
    }
    function test_reference_right_order_and_new_tray() {
        const chat = Defaults.tray[0];
        compare(Defaults.right(["tray:new", chat]), [chat, "tray:new"].concat(["sunset", "vpn", "ram", "disk", "cpu", "network-speed", "updates", "volume", "battery", "bluetooth", "network", "settings", "presentation", "clock", "theme", "power"]));
    }
    function test_blueberry_tray_icon_is_hidden() {
        verify(Defaults.trayHidden({id: "BlueBerry"}));
        verify(Defaults.trayHidden({id: "blueberry"}));
        verify(!Defaults.trayHidden({id: "Fcitx"}));
        verify(!Defaults.trayHidden({}));
        verify(!Defaults.trayHidden(null));
    }
    function test_new_metrics_join_existing_saved_order() {
        compare(Order.arrange(["battery", "ram", "theme"], ["battery", "ram", "disk", "cpu", "updates", "theme"]), ["battery", "ram", "disk", "cpu", "updates", "theme"]);
        compare(Order.arrange(["left:layout", "left:applications"], ["left:layout", "left:separator", "left:applications"]), ["left:layout", "left:separator", "left:applications"]);
    }
    function test_updates_join_saved_order_without_resetting_custom_modules() {
        compare(Order.arrange(["clock", "cpu", "theme", "volume"], ["cpu", "updates", "theme", "volume", "clock"]),
            ["clock", "cpu", "updates", "theme", "volume"]);
    }
    function test_output_orders_preserve_global_and_other_displays() {
        const old={leftOrder:["b","a"],monitorOrders:{"HDMI-A-1":{leftOrder:["a","b"]}},custom:"keep"};
        const profiles=Order.moveOutput(old,"eDP-1","left",["a","b"],"a","b");
        compare(profiles["eDP-1"].leftOrder,["a","b"]);compare(profiles["HDMI-A-1"].leftOrder,["a","b"]);
        compare(old.monitorOrders["eDP-1"],undefined);compare(old.leftOrder,["b","a"]);
        verify(Order.validMonitors(profiles));verify(!Order.validMonitors({"bad":{order:["clock","clock"]}}));
        verify(!Order.validMonitors({"bad":{leftOrder:"clock"}}));verify(!Order.validMonitors([]));
        compare(Order.outputOrder({monitorOrders:profiles},"eDP-1","left"),["a","b"]);
    }
    function test_each_bar_keeps_its_own_list() {
        compare(Order.fieldFor("right"), "order");
        compare(Order.fieldFor("left"), "leftOrder");
        compare(Order.fieldFor("i3"), "i3Order");
        const keys = ["i3:a", "i3:b", "tray:c"];
        const profiles = Order.moveOutput({order: ["clock"], leftOrder: ["x"]}, "eDP-1", "i3", keys, "tray:c", "i3:a");
        compare(profiles["eDP-1"].i3Order, ["tray:c", "i3:a", "i3:b"]);
        compare(profiles["eDP-1"].order, undefined);
        compare(Order.outputOrder({monitorOrders: profiles}, "eDP-1", "i3"), ["tray:c", "i3:a", "i3:b"]);
        compare(Order.outputOrder({monitorOrders: profiles}, "eDP-1", "right"), undefined);
        verify(Order.validMonitors(profiles));
        verify(!Order.validMonitors({"eDP-1": {i3Order: ["i3:a", "i3:a"]}}));
        verify(!Order.validMonitors({"eDP-1": {i3Order: "i3:a"}}));
    }
    function test_tray_keys_tell_repeated_applications_apart() {
        const items = [{id: "chrome_status_icon_1", title: "ChatGPT"}, {id: "chrome_status_icon_1", title: "Claude"},
                       {id: "chrome_status_icon_1", title: "ChatGPT"}, {id: "Fcitx", tooltipTitle: "Input Method"}, {}];
        compare(Defaults.trayKey(items, 0), "tray:chrome_status_icon_1%3AChatGPT");
        compare(Defaults.trayKey(items, 1), "tray:chrome_status_icon_1%3AClaude");
        compare(Defaults.trayKey(items, 2), "tray:chrome_status_icon_1%3AChatGPT#1");
        compare(Defaults.trayKey(items, 3), "tray:Fcitx%3AInput%20Method");
        compare(Defaults.trayKey(items, 4), "tray:tray%3A");
    }
    function test_default_order() {
        compare(Order.arrange([], ["tray:a", "vpn", "network", "clock"]), ["tray:a", "vpn", "network", "clock"]);
    }
    function test_move_clock_to_start() {
        const keys = ["vpn", "volume", "clock"];
        compare(Order.move([], keys, "clock", "vpn"), ["clock", "vpn", "volume"]);
        compare(Order.move(["clock", "vpn", "volume"], keys, "clock", ""), keys);
    }
    function test_missing_tray_retains_position() {
        const saved = ["clock", "tray:a", "vpn", "tray:b", "network"];
        compare(Order.arrange(saved, ["tray:b", "vpn", "network", "clock"]), ["clock", "vpn", "tray:b", "network"]);
        compare(Order.arrange(saved, ["tray:a", "tray:b", "vpn", "network", "clock"]), saved);
    }
    function test_new_tray_preserves_custom_order() {
        compare(Order.arrange(["clock", "vpn", "volume"], ["tray:new", "vpn", "volume", "clock"]), ["clock", "tray:new", "vpn", "volume"]);
    }
    function test_invalid_or_duplicate_keys() {
        compare(Order.arrange(["vpn", "vpn", null, ""], ["vpn", "clock"]), ["vpn", "clock"]);
        compare(Order.move(["vpn", "clock"], ["vpn", "clock"], "absent", "vpn"), ["vpn", "clock"]);
        compare(Order.move(["vpn", "clock"], ["vpn", "clock"], "vpn", "vpn"), ["vpn", "clock"]);
    }
    function test_move_keeps_disconnected_icon() {
        compare(Order.move(["vpn", "tray:missing", "clock"], ["vpn", "clock"], "clock", "vpn"), ["clock", "vpn", "tray:missing"]);
    }
}
