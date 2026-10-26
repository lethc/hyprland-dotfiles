pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/NativeMaximize.js" as Native

TestCase {
    name: "NativeMaximize"
    function test_explicit_identity_and_requested_state() {
        compare(Native.request("quickshell-snap,maximize,0xABC,123,427"), {action:"maximize",address:"0xabc",expectedPid:123,stableId:427});
        compare(Native.request("quickshell-snap,unmaximize,0xABC,123,427").action,"unmaximize");
        compare(Native.request("quickshell-snap,toggle-maximize,0xABC,123,427").action,"toggle-maximize");
    }
    function test_ignores_other_or_malformed_packets() {
        for (const data of [null,"quickshell-dock,maximize,0xabc,123,427", "quickshell-snap,move,0xabc,123,427",
            "quickshell-snap,maximize,0xabc,123,427,extra","quickshell-snap,maximize,0xabc;exec,123,427",
            "quickshell-snap,maximize,0xabc,0,427","quickshell-snap,maximize,0xabc,123,-1",
            "quickshell-snap,maximize,0xabc,123,NaN","quickshell-snap,maximize,0xabc,123,9007199254740992"])
            compare(Native.request(data),null);
    }
}
