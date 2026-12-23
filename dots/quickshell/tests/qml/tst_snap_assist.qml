pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../panels/SnapAssistLogic.js" as Assist
TestCase {
    name: "SnapAssist"
    function test_selected_layout_is_preserved_for_every_candidate_count() {
        const zones = [[0,0,.5,.5],[.5,0,.5,.5],[0,.5,.5,.5],[.5,.5,.5,.5]];
        compare(Assist.remaining(zones[1], zones, []), [zones[0], zones[2], zones[3]]);
        const fixed = [{rect: zones[0]}];
        compare(Assist.remaining(zones[1], zones, fixed), [zones[2], zones[3]]);
        fixed.push({rect: zones[3]});
        compare(Assist.remaining(zones[1], zones, fixed), [zones[2]]);
        fixed.push({rect: zones[2]});
        compare(Assist.remaining(zones[1], zones, fixed), []);
    }
    function test_halves_finish_after_one_choice_and_full_area_has_no_suggestions() {
        const halves = [[0,0,.5,1],[.5,0,.5,1]];
        compare(Assist.remaining(halves[0], halves, []), [halves[1]]);
        compare(Assist.remaining(halves[0], halves, [{rect: halves[1]}]), []);
        compare(Assist.remaining([0,0,1,1], [[0,0,1,1]], []), []);
    }
    function test_the_last_window_goes_along_with_the_choice() {
        const thirds = [[0,0,1/3,1],[1/3,0,1/3,1],[2/3,0,1/3,1]], b = {address: "0xb"}, c = {address: "0xc"}, d = {address: "0xd"};
        const context = candidates => ({anchorRect: thirds[0], baseZones: thirds, candidates: candidates});
        compare(Assist.placements(context([b, c]), b, thirds[2]), [{address: "0xb", rect: thirds[2]}, {address: "0xc", rect: thirds[1]}]);
        compare(Assist.placements(context([b, c, d]), b, thirds[2]), [{address: "0xb", rect: thirds[2]}]);
        compare(Assist.placements(context([b]), b, thirds[1]), [{address: "0xb", rect: thirds[1]}]);
    }
    function test_thumbnail_grid_stays_inside_zone_and_scrolls_when_crowded() {
        for (const width of [280, 440, 680, 940])
            for (const height of [220, 360, 1000])
                for (let count = 1; count <= 40; ++count) {
                    const grid = Assist.thumbnails(count, width, height);
                    compare(grid.boxes.length, count);
                    for (let i=0; i<count; ++i) {
                        const a=grid.boxes[i];
                        verify(a.x >= 19 && a.y >= 19 && a.width > 100 && a.height >= 120);
                        verify(a.x+a.width <= width-19 && a.y+a.height <= grid.height-19);
                        for (let j=i+1; j<count; ++j) {
                            const b=grid.boxes[j];
                            verify(!Assist.overlap([a.x,a.y,a.width,a.height],[b.x,b.y,b.width,b.height]));
                        }
                    }
                }
        verify(Assist.thumbnails(40,440,220).height > 220);
        compare(Assist.thumbnails(0,440,220).boxes, []);
    }
}
