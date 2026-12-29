pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../core/ControlLayout.js" as Controls
import "../../core/ControlCatalog.js" as Catalog

TestCase {
    name:"ControlCenterLayout"
    function test_upgrade_keeps_existing_bar_and_panel_controls() {
        verify(Controls.inPlace({},"network","bar"));verify(Controls.inPlace({},"network","panel"));
        verify(Controls.inPlace({},"clock","bar"));verify(!Controls.inPlace({},"clock","panel"));
        verify(!Controls.inPlace({},"notifications","bar"));verify(Controls.inPlace({},"notifications","panel"));
        compare(Controls.location({},"app:example"),"gallery");
    }
    function test_reference_bar_and_quick_settings_defaults() {
        const ids=Catalog.base(false).map(c=>c.id);
        compare(Controls.order({},ids,"bar"),["sunset","vpn","ram","disk","cpu","network-speed","record","updates","volume","battery","bluetooth","network","settings","clock"]);
        compare(Controls.order({},ids,"panel"),["account","power","network","microphone","media","vpn","notifications","brightness","volume","theme","colour-mode","lock","language","system","presentation","stage"]);
        compare(Controls.location({},"power"),"panel");compare(Controls.location({},"theme"),"panel");
        compare(Controls.location({},"bluetooth"),"bar");
        // There to be added, and nowhere until then.
        verify(ids.includes("wallpaper"));compare(Controls.location({},"wallpaper"),"gallery");
        compare(Controls.shape({},"system",Catalog.base(false).find(c=>c.id==="system")),"pill");
        const custom={controls:{power:{location:"bar"},theme:{location:"both"},system:{shape:"circle"}}};
        compare(Controls.location(custom,"power"),"bar");compare(Controls.location(custom,"theme"),"both");
        compare(Controls.shape(custom,"system",{}),"circle");
        compare(Controls.barKey("power"),"power");compare(Controls.barKey("theme"),"theme");
    }
    function test_the_account_leads_saved_orders_until_moved() {
        const ids=["network","media","account"],saved={version:1,controls:{},order:["network","media"]};
        compare(Controls.order(saved,ids,"panel"),["account","network","media"]);
        const moved=Controls.move(saved,"account","panel","media");
        compare(Controls.order(moved,ids,"panel"),["network","account","media"]);
        compare(Controls.shape({},"account",Catalog.base(false).find(c=>c.id==="account")),"triple");
        compare(Controls.order(saved,["network","power","account"],"panel"),["account","power","network"]);
    }
    function test_moves_are_exclusive_and_keep_other_preferences() {
        let old={version:1,controls:{volume:{shape:"wide",location:"both"}},custom:"preserved"};
        const before=JSON.stringify(old);
        let moved=Controls.move(old,"volume","bar","clock");
        compare(moved.custom,"preserved");compare(moved.controls.volume.shape,"wide");
        verify(Controls.inPlace(moved,"volume","bar"));verify(!Controls.inPlace(moved,"volume","panel"));
        compare(JSON.stringify(old),before);
        moved=Controls.move(moved,"volume","gallery","");verify(!Controls.inPlace(moved,"volume","bar"));
        moved=Controls.move(moved,"volume","panel","network");compare(JSON.stringify(moved.order.slice(0,4)),JSON.stringify(["account","power","volume","network"]));
    }
    function test_persistence_round_trip_retains_offline_apps() {
        const meta={id:"audio:app:player",name:"Player",icon:"audio-x-generic",kind:"audio",category:"Audio"};
        let state=Controls.move({},meta.id,"panel","network",meta);
        state=Controls.configure(state,meta.id,{shape:"pill"},meta);
        const loaded=JSON.parse(JSON.stringify(state));
        verify(Controls.valid(loaded));compare(loaded.remembered[meta.id].name,"Player");
        compare(Controls.shape(loaded,meta.id,null),"pill");
        compare(Controls.order(loaded,["network",meta.id],"panel"),[meta.id,"network"]);
    }
    function test_stopped_players_and_streams_keep_their_default_size() {
        const meta={id:"audio:app:player",name:"Player",icon:"audio-x-generic",kind:"audio",category:"Audio",shape:"wide"};
        const saved=JSON.parse(JSON.stringify(Controls.move({},meta.id,"panel","",meta)));
        compare(Controls.shape(saved,meta.id,saved.remembered[meta.id]),"wide");
        compare(Controls.shape({},"player:old",{kind:"player"}),"square");
        compare(Controls.shape({},"audio:old",{kind:"audio"}),"wide");
    }
    function test_invalid_data_never_replaces_state() {
        verify(!Controls.valid({version:1,controls:[],order:[]}));
        verify(!Controls.valid({version:1,controls:{volume:{shape:"broken"}}}));
        verify(!Controls.valid({version:1,controls:{volume:{location:"desktop"}}}));
        verify(!Controls.valid({version:1,controls:{},order:"volume"}));
        verify(!Controls.valid({version:1,controls:{},remembered:{x:null}}));
        compare(Controls.configure({},"volume",{location:"broken"}),null);
    }
    function test_monitor_order_and_empty_bars_preserve_other_preferences() {
        const old={version:1,controls:{},remembered:{},custom:"keep",monitorBars:{"eDP-1":["volume","clock"]}};
        const next=Controls.monitorMove(old,"HDMI-A-1","theme","clock",true,["volume","clock"]);
        compare(next.monitorBars["HDMI-A-1"],["volume","theme","clock"]);compare(next.monitorBars["eDP-1"],["volume","clock"]);
        compare(Controls.monitorMove(old,"eDP-1","volume","volume",true,[]),old);
        compare(Controls.resetMonitor({},"eDP-1"),null);
        compare(old.monitorBars["HDMI-A-1"],undefined);compare(next.custom,"keep");verify(Controls.valid(next));
        compare(Controls.monitorOrder(next,"HDMI-A-1",["tray:item","clock","theme","volume"]),["tray:item","volume","theme","clock"]);
        let empty=Controls.monitorMove(old,"eDP-1","clock","",false,[]);
        empty=Controls.monitorMove(empty,"eDP-1","volume","",false,[]);
        compare(Controls.monitorIds(empty,"eDP-1",["clock"]),[]);
        const reset=Controls.resetMonitor(next,"HDMI-A-1");compare(reset.monitorBars["HDMI-A-1"],undefined);verify(Controls.valid(reset));
        for(const monitorBars of [[],{"bad":[3]},{"bad":["volume","volume"]}])verify(!Controls.valid({version:1,controls:{},monitorBars}));
    }
    function test_all_shapes_pack_without_overlap() {
        const items=Array.from({length:28},(_,i)=>({id:String(i),shape:["circle","square","pill","wide"][i%4]}));
        for(const width of [280,344,408]){
            const result=Controls.pack(items,width);compare(result.boxes.length,items.length);
            result.boxes.forEach((a,index)=>{
                verify(a.x>=0&&a.y>=0&&a.x+a.width<=width+.001&&a.y+a.height<=result.height+.001);
                result.boxes.slice(index+1).forEach(b=>verify(a.x+a.width<=b.x||b.x+b.width<=a.x||a.y+a.height<=b.y||b.y+b.height<=a.y));
            });
        }
    }
    function test_drop_regions_handle_different_monitor_offsets() {
        const regions={external:{bar:{x:0,y:0,width:1920,height:24},panel:{x:1552,y:80,width:344,height:800}},laptop:{bar:{x:1120,y:1080,width:1366,height:24},panel:{x:2118,y:1174,width:344,height:480}}};
        compare(Controls.dropTarget(regions,2200,1090),{place:"bar",output:"laptop"});
        compare(Controls.dropTarget(regions,2200,1265),{place:"panel",output:"laptop"});
        compare(Controls.dropTarget(regions,1600,700),{place:"panel",output:"external"});
        compare(Controls.dropTarget(regions,1300,1415).place,"gallery");
        compare(Controls.dropTarget(regions,1900,500).place,"gallery");
    }
    function test_a_carried_control_lands_where_the_pointer_is() {
        // Cells of 80 with gaps of 8: four circles fill the first row, and a pill and two more the second.
        const items=[["a","circle"],["b","circle"],["c","circle"],["d","circle"],["e","pill"],["f","circle"],["g","circle"]].map(([id,shape])=>({id,shape}));
        const at=(id,x,y)=>Controls.landing(items,344,items.find(i=>i.id===id),x,y);
        const order=(id,x,y)=>Controls.placed(items,items.find(i=>i.id===id),at(id,x,y).before).map(i=>i.id).join("");
        // Forwards and backwards it takes the cell it is over, also the last one.
        compare(at("a",216,40).box.x,176);compare(order("a",216,40),"bcadefg");
        compare(at("d",40,40).box.x,0);compare(order("d",40,40),"dabcefg");
        compare(at("a",304,128).before,"");compare(order("a",304,128),"bcdefga");
        // Over its own place, or close to it, nothing changes.
        for(const item of items){const box=Controls.pack(items,344).boxes.find(b=>b.id===item.id);
            const same=Controls.landing(items,344,item,box.x+box.width/2+9,box.y+box.height/2-9);
            compare(same.box,box);compare(Controls.placed(items,item,same.before),items);}
        // One that comes from the gallery or the bar, and the first one of an empty panel.
        const fresh=Controls.landing(items,344,{id:"new",shape:"wide"},170,128);
        compare(fresh.box,{id:"new",x:0,y:88,width:344,height:80});
        compare(Controls.landing([],344,{id:"new",shape:"circle"},300,300).box.x,0);
    }
    function test_the_panel_keeps_the_order_that_was_shown_with_unsaved_controls() {
        const saved={version:1,controls:{},order:["account","power","network"]};
        const ids=["account","power","network","media","lock"];
        const last=Controls.enterPanel(saved,ids,"power","",null);
        compare(Controls.order(last,ids,"panel"),["account","network","media","lock","power"]);
        const middle=Controls.enterPanel(saved,ids,"account","lock",null);
        compare(Controls.order(middle,ids,"panel"),["power","network","media","account","lock"]);
        compare(saved.order.length,3);
    }
    function test_resize_gesture_and_bilingual_registry() {
        compare(Controls.resizeShape(80,80,80),"circle");compare(Controls.resizeShape(168,168,80),"square");
        compare(Controls.resizeShape(168,80,80),"pill");compare(Controls.resizeShape(256,80,80),"triple");
        compare(Controls.pack([{id:"a",shape:"triple"},{id:"p",shape:"circle"}],344).boxes[1].y,0);compare(Controls.resizeShape(344,80,80),"wide");
        compare(Catalog.base(false).find(c=>c.id==="volume").name,"Volumen");
        compare(Catalog.base(true).find(c=>c.id==="volume").name,"Volume");
        compare(new Set(Catalog.base(true).map(c=>c.id)).size,Catalog.base(true).length);
    }
}
