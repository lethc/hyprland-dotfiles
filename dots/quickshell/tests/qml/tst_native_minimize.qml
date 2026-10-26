pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/NativeMinimize.js" as Native

TestCase {
    name: "NativeMinimize"
    function test_native_request_keeps_explicit_identity() {
        const request=Native.request("quickshell-dock,minimize,0xABC,123,427");
        compare(request,{action:"minimize",address:"0xabc",expectedPid:123,expectedStableId:427});
        verify(Native.matches({pid:123,stableId:"1ab"},request));
        compare(Native.matches({pid:124,stableId:"1ab"},request),false);
        compare(Native.matches({pid:123,stableId:"1ac"},request),false);
        compare(Native.matches(null,request),false);
    }
    function test_invalid_or_other_events_are_ignored() {
        for (const data of [null,"quickshell-snap,minimize,0xabc,123,427",
            "quickshell-dock,restore,0xabc,123,427","quickshell-dock,minimize,0xabc,123,427,extra",
            "quickshell-dock,minimize,0xabc;exec,123,427","quickshell-dock,minimize,0xabc,-1,427",
            "quickshell-dock,minimize,0xabc,0,427","quickshell-dock,minimize,0xabc,123,0",
            "quickshell-dock,minimize,0xabc,123,NaN","quickshell-dock,minimize,0xabc,123,9007199254740992"])
            compare(Native.request(data),null);
    }
    function test_duplicates_match_only_the_same_window_and_action() {
        const request=Native.request("quickshell-dock,minimize,0xabc,123,427");
        verify(Native.sameRequest(request,Object.assign({},request)));
        compare(Native.sameRequest(null,request),false);
        for (const changed of [{action:"restore"},{address:"0xdef"},{expectedPid:124},{expectedStableId:428}])
            compare(Native.sameRequest(request,Object.assign({},request,changed)),false);
    }
}
