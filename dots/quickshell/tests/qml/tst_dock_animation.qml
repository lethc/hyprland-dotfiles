pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/DockAnimation.js" as Geometry
TestCase {
    name: "DockAnimation"
    function test_restore_uses_destination_workspace_before_parked_monitor() {
        const outputs=[{name:"HDMI-A-1",id:1},{name:"eDP-1",id:0}];
        const record={workspace:"2",monitor:0,geometry:{monitorName:"eDP-1"}};
        compare(Geometry.restoreOutput(record,{monitor:0},[{name:"2",monitor:{name:"HDMI-A-1"}}],outputs),"HDMI-A-1");
        compare(Geometry.restoreOutput(record,{monitor:1},[],outputs),"eDP-1");
        compare(Geometry.restoreOutput({monitor:1},{monitor:0},[],outputs),"HDMI-A-1");
        compare(Geometry.restoreOutput(null,{monitor:0},[],outputs),"eDP-1");
    }
    function test_global_to_local_for_offset_and_negative_outputs() {
        compare(Geometry.localRect({at:[1250,1205],size:[900,500]},{x:1120,y:1080}),{x:130,y:125,width:900,height:500});
        compare(Geometry.localRect({at:[-1800,50],size:[900,500]},{x:-1920,y:0}),{x:120,y:50,width:900,height:500});
        compare(Geometry.localRect({at:{0:1250,1:1205,length:2},size:{0:900,1:500,length:2}},{x:1120,y:1080}),{x:130,y:125,width:900,height:500});
        compare(Geometry.localRect({at:[NaN,1],size:[4,5]},{x:0,y:0}),null);
        compare(Geometry.localRect({at:[1,1],size:[0,5]},{x:0,y:0}),null);
    }
    function test_new_thumbnail_survives_overflow_and_ipc_handoff() {
        const old = {kind: "minimized", id: "window:old", address: "old"};
        const pending = {kind: "minimized", id: "window:new", address: "new", name: "pending"};
        const actual = {kind: "minimized", id: "window:new", address: "new", name: "actual"};
        compare(Geometry.visibleThumbnails([old], pending, 1), [pending]);
        compare(Geometry.visibleThumbnails([actual, old], pending, 1), [actual]);
        compare(Geometry.visibleThumbnails([old, actual], null, 1), [actual]);
        compare(Geometry.visibleThumbnails([old], null, 2), [old]);
        compare(Geometry.visibleThumbnails([], null, 1), []);
        compare(Geometry.visibleThumbnails([old], pending, 2), [old, pending]);
    }
    function test_order_follows_minimization_instead_of_window_creation() {
        const first = {id: "window:first", address: "first"};
        const second = {id: "window:second", address: "second"};
        const legacy = {id: "window:legacy", address: "legacy"};
        const snapshot = [second, legacy, first];
        const ordered = Geometry.orderedThumbnails(snapshot, ["first", "second"]);
        compare(ordered, [legacy, first, second]);
        compare(snapshot, [second, legacy, first]);
        compare(Geometry.visibleThumbnails(ordered, null, 1), [second]);
        compare(Geometry.orderedThumbnails(snapshot, ["second", "first"]), [legacy, second, first]);
    }
    function test_minimize_only_targets_its_own_window_thumbnail() {
        const entries = [
            {kind: "app", id: "pinned", appId: "browser"},
            {kind: "downloads", id: "downloads"},
            {kind: "minimized", id: "window:one", appId: "browser"},
            {kind: "minimized", id: "window:two", appId: "browser"}
        ];
        compare(Geometry.targetIndex(entries, "window:one", "browser", "pinned", false), 2);
        compare(Geometry.targetIndex(entries, "window:two", "browser", "pinned", false), 3);
        compare(Geometry.targetIndex(entries, "window:absent", "browser", "pinned", false), -1);
        // Restore continues to originate from the clicked pinned icon/thumbnail.
        compare(Geometry.targetIndex(entries, "window:two", "browser", "pinned", true), 0);
        compare(Geometry.targetIndex(entries, "window:two", "browser", "window:two", true), 3);
        compare(Geometry.targetIndex(entries, "window:two", "unknown", "", true), 3);
    }
    ListModel { id: slots; dynamicRoles: true }
    Repeater {
        id: delegates
        model: slots
        Item {
            required property var model
            property var entry: Geometry.entrySnapshot(model)
        }
    }
    function test_thumbnail_delegate_survives_app_updates_and_slot_reservation() {
        const app = {kind: "app", id: "app", active: false};
        const thumbnail = {kind: "minimized", id: "window:first", address: "first"};
        Geometry.reconcileEntries(slots, [app, thumbnail]);
        tryCompare(delegates, "count", 2);
        const original = delegates.itemAt(1);
        verify(original);
        Geometry.reconcileEntries(slots, [Object.assign({}, app, {active: true}), thumbnail]);
        compare(delegates.itemAt(1), original);
        const pending = {kind: "minimized", id: "window:next", address: "next"};
        Geometry.reconcileEntries(slots, [app, thumbnail, pending]);
        tryCompare(delegates, "count", 3);
        const reserved = delegates.itemAt(2);
        compare(delegates.itemAt(1), original);
        Geometry.reconcileEntries(slots, [thumbnail, Object.assign({}, pending, {name: "Parked"})]);
        compare(delegates.itemAt(0), original);
        compare(delegates.itemAt(1), reserved);
        compare(slots.get(1).name, "Parked");
        const snapshot = reserved.entry;
        Geometry.reconcileEntries(slots, []);
        compare(delegates.count, 0);
        compare(snapshot.name, "Parked");
        compare(Geometry.entrySnapshot(null).kind, "");
    }
    function test_native_titlebar_extends_the_frame_without_resizing_content() {
        const client = {x:350,y:200,width:620,height:360};
        const bar = {x:0,y:-40,width:620,height:40,image:"data:image/png;base64,AAAA"};
        compare(Geometry.decorationData(bar), bar);
        compare(Geometry.frameRect(client, bar), {x:350,y:160,width:620,height:400});
        compare(Geometry.frameRect(client, null), client);
        compare(Geometry.decorationData({}), null);
        compare(Geometry.decorationData(Object.assign({}, bar, {height:-1})), null);
        compare(Geometry.decorationData(Object.assign({}, bar, {y:NaN})), null);
        compare(Geometry.decorationData(Object.assign({}, bar, {image:"file:///tmp/untrusted"})), null);
        compare(Geometry.decorationData(Object.assign({}, bar, {width:9000})), null);
        compare(Geometry.frameRect({x:-1500,y:100,width:620,height:360}, bar),
            {x:-1500,y:60,width:620,height:400});
    }
    function test_launchpad_prefix_keeps_thumbnail_identity_and_animation_targets() {
        const app = {kind: "app", id: "app:kitty", appId: "kitty"};
        const thumbnail = {kind: "minimized", id: "window:first", address: "first"};
        Geometry.reconcileEntries(slots, [app, thumbnail]);
        tryCompare(delegates, "count", 2);
        const original = delegates.itemAt(1);
        const entries = [{kind: "launchpad", id: "launchpad"}, app, thumbnail];
        Geometry.reconcileEntries(slots, entries);
        tryCompare(delegates, "count", 3);
        compare(delegates.itemAt(2), original);
        compare(Geometry.targetIndex(entries, "window:first", "kitty", "app:kitty", false), 2);
        compare(Geometry.targetIndex(entries, "window:first", "kitty", "app:kitty", true), 1);
        compare(Geometry.targetIndex(entries, "window:first", "kitty", "", true), 1);
        Geometry.reconcileEntries(slots, []);
    }
}
