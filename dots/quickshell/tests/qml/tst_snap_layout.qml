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
    function test_scaled_rotated_monitor_and_reservations() {
        const a=Logic.area({width:1920,height:1080,scale:1.5,transform:1,reserved:[10,24,20,60]});
        compare(a,{x:19,y:33,width:672,height:1178});
        const left=Logic.zoneBox([0,0,.5,1],a.width,a.height,12);
        const right=Logic.zoneBox([.5,0,.5,1],a.width,a.height,12);
        compare(right.x-left.width,12);
        compare(right.x+right.width,a.width);
    }
}
