pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../panels/SnapLogic.js" as Logic
TestCase {
    name: "SnapLayouts"
    property var layouts: [{zones:[[0,0,.5,1],[.5,0,.5,1]]},{zones:[[0,0,.5,.5],[.5,0,.5,.5],[0,.5,.5,.5],[.5,.5,.5,.5]]}]
    function test_each_zone_center_selects_the_correct_zone() {
        for (const width of [800,1366,1920]) {
            const p=Logic.picker(width,layouts.length);
            for(let i=0;i<layouts.length;++i) for(let j=0;j<layouts[i].zones.length;++j) {
                const z=layouts[i].zones[j];
                const x=p.x+16+i*(p.cardWidth+10)+4+(z[0]+z[2]/2)*(p.cardWidth-8);
                const y=p.y+30+4+(z[1]+z[3]/2)*50;
                compare(Logic.hit(layouts,width,x,y),{layout:i,zone:j});
            }
        }
    }
    function test_drop_outside_or_between_zones_cancels() {
        const p=Logic.picker(1366,layouts.length);
        compare(Logic.hit(layouts,1366,0,0),null);
        compare(Logic.hit(layouts,1366,p.x+16+p.cardWidth/2,p.y+59),null);
        compare(Logic.hit(layouts,1366,p.x+16,p.y+110),null);
    }
    function test_top_drop_defaults_to_complete_and_explicit_zones_win() {
        const options=layouts.concat([{name:"Any translated label",zones:[[0,0,1,1]]}]);
        for (const width of [800,1366,1920]) {
            for (const x of [0,width/2,width-1]) {
                for (const y of [0,12,24]) {
                    compare(Logic.drop(options,width,x,y,true),{layout:2,zone:0});
                    compare(Logic.drop(options,width,x,y,false),null);
                }
            }
            const p=Logic.picker(width,options.length);
            const x=p.x+16+4+(p.cardWidth-8)*.25;
            const y=p.y+30+4+25;
            compare(Logic.drop(options,width,x,y,true),{layout:0,zone:0});
            for (const y of [25,180,240,400]) compare(Logic.drop(options,width,0,y,true),null);
            for (const x of [-1,width,width+1]) compare(Logic.drop(options,width,x,0,true),null);
        }
        compare(Logic.complete([{zones:[[0,0,1,1]]},...layouts]),{layout:0,zone:0});
        compare(Logic.drop(layouts,1366,0,0,true),null);
        compare(Logic.drop(options,1366,NaN,0,true),null);
        compare(Logic.drop(options,1366,0,-1,true),null);
    }
    function test_drag_identity_is_required_before_applying_default() {
        const drag={address:"0xabc",expectedPid:123,stableId:456,monitor:"HDMI-A-1"};
        verify(Logic.sameDrag(drag,Object.assign({},drag)));
        compare(Logic.sameDrag(null,drag),false);
        for (const changed of [{address:"0xdef"},{expectedPid:124},{stableId:457},{monitor:"eDP-1"}])
            compare(Logic.sameDrag(drag,Object.assign({},drag,changed)),false);
    }
    function test_scaled_rotated_monitor_and_reservations() {
        const a=Logic.area({width:1920,height:1080,scale:1.5,transform:1,reserved:[10,24,20,60]});
        compare(a,{x:19,y:33,width:672,height:1178});
        const flush=Logic.area({width:1920,height:1080,scale:1.5,transform:1,reserved:[10,24,20,60]},true);
        compare(flush,{x:10,y:24,width:690,height:1196});
        // Beside a desktop widget: always a margin next to it, and fewer zones where they would not fit.
        const plain={width:1920,height:1080,scale:1,transform:0,reserved:[0,24,0,0]};
        compare(Logic.area(plain,false,[0,300]),{x:9,y:33,width:1602,height:1038});
        compare(Logic.area(plain,true,[0,300]),{x:0,y:24,width:1611,height:1056});
        compare(Logic.area(plain,true,[300,0]),{x:309,y:24,width:1611,height:1056});
        compare(Logic.options(layouts,Object.assign({},plain,{width:1366,height:768})).length,2);
        compare(Logic.options(layouts,Object.assign({},plain,{width:1366,height:768}),[0,500]).length,0);
        const left=Logic.zoneBox([0,0,.5,1],a.width,a.height,12);
        const right=Logic.zoneBox([.5,0,.5,1],a.width,a.height,12);
        compare(right.x-left.width,12);
        compare(right.x+right.width,a.width);
    }
}
