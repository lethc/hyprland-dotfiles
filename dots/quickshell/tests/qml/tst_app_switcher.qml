import QtQuick
import QtTest
import "../../panels/AppSwitchLogic.js" as Logic
TestCase {
    name: "AppSwitcher"
    function test_groups_mru_without_mutating_input() {
        const rows=[{id:"a",rank:3},{id:"b",rank:0},{id:"a",rank:1}];
        const groups=Logic.groups(rows);
        compare(groups.length,2);compare(groups[0].id,"b");compare(groups[1].windows.length,2);compare(rows[0].rank,3);
    }
    function test_minimized_require_restore() {
        const hidden={minimized:true,pid:10}, visible={minimized:false,pid:20};
        const group={windows:[hidden,visible]};
        compare(Logic.target(group,false,-1),visible);compare(Logic.target(group,true,-1),hidden);
        compare(Logic.target({windows:[hidden]},false,-1),null);
        compare(Logic.target(group,false,0),null);compare(Logic.target(group,true,0),hidden);
        compare(Logic.target(group,false,1),visible);compare(Logic.target(null,true,0),null);
    }
    function test_same_app_windows_only() {
        const rows=[{id:"app",address:"one",rank:-1,title:"Primera",minimized:false},
                    {id:"other",address:"other",rank:1},
                    {id:"app",address:"two",rank:2,title:"Segunda",minimized:true}];
        const list=Logic.entries(rows,"one",true);
        compare(list.length,2);compare(list[0].name,"Primera");compare(list[1].name,"Segunda");
        compare(list[1].windows[0].minimized,true);
        compare(Logic.entries(rows,"missing",true).length,0);
        compare(Logic.entries(rows,"one",false).length,2);
    }
    function test_cycle_wraps() {
        compare(Logic.step(0,-1,3),2);compare(Logic.step(2,1,3),0);compare(Logic.step(0,1,0),0);
    }
}
