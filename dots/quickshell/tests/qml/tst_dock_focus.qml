pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/DockFocus.js" as Focus
TestCase {
    name: "DockFocus"
    function window(name, pid, workspace, history, app, title) {
        return {address:name, name:name, title:title || name, workspace:{name:workspace}, lastIpcObject:{pid:pid,focusHistoryID:history,class:app || "org.telegram.desktop",mapped:true,hidden:false}};
    }
    function test_returns_to_media_when_parent_precedes_it_in_the_model() {
        const main=window("main",10,"9",3), media=window("media",10,"9",2,"org.telegram.desktop._hash","Media viewer");
        compare(Focus.choose([main,media],null,"parking"),media);
        main.lastIpcObject.focusHistoryID=0;
        compare(Focus.choose([main,media],null,"parking"),media);
        compare(Focus.choose([main,media],media,"parking"),media);
    }
    function test_hidden_or_minimized_viewer_does_not_take_focus() {
        const main=window("main",10,"9",3), media=window("media",10,"9",0,null,"Media viewer");
        media.lastIpcObject.hidden=true;
        compare(Focus.choose([main,media],null,"parking"),main);
        media.lastIpcObject.hidden=false;media.workspace.name="parking";
        compare(Focus.choose([main,media],null,"parking"),main);
    }
    function test_other_workspace_or_account_does_not_hijack_selection() {
        const main=window("main",10,"9",0), media=window("media",10,"8",2,null,"Media viewer");
        compare(Focus.choose([main,media],null,"parking"),main);
        media.workspace.name="9";media.lastIpcObject.pid=11;
        compare(Focus.choose([main,media],null,"parking"),main);
    }
    function test_last_used_window_and_existing_cycle_for_other_apps() {
        const a=window("a",20,"2",4,"kitty"), b=window("b",21,"3",1,"kitty");
        compare(Focus.choose([a,b],null,"parking"),b);
        compare(Focus.choose([a,b],b,"parking"),a);
        compare(Focus.choose([a,b],a,"parking"),b);
    }
    function test_minimized_restore_and_unknown_history() {
        const a=window("a",20,"parking",-1),b=window("b",21,"parking",3);
        compare(Focus.choose([a,b],null,"parking"),a);
        a.workspace.name="2";b.workspace.name="3";
        compare(Focus.choose([a,b],null,"parking"),b);
        compare(Focus.choose([],null,"parking"),null);
    }
    function test_live_focus_history_wins_over_stale_ipc_order() {
        const oldMain=window("old",10,"9",0), newMain=window("new",20,"8",2), media=window("media",20,"8",3,null,"Media viewer");
        const order=[{address:"media",pid:20},{address:"new",pid:20}];
        compare(Focus.choose([oldMain,newMain,media],null,"parking",order),media);
        order[0].pid=99;order[1].pid=99;
        compare(Focus.choose([oldMain,newMain,media],null,"parking",order),oldMain);
    }
    function test_account_ids_and_normal_telegram_dialogs() {
        verify(Focus.isTelegram("org.telegram.desktop._account_hash"));
        verify(!Focus.isTelegram("org.telegram.desktopish"));
        verify(!Focus.mediaViewer(window("Settings",10,"9",0)));
        verify(!Focus.mediaViewer(window("Media viewer",10,"9",0,"other-app")));
    }
}
