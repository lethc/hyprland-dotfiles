"""Exercise production control gestures under Qt without touching user state."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class ControlCenterTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_pointer_grabs_cancel_persistence_and_control_editing(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for folder in ['core','widgets','services','panels']:(root/folder).mkdir()
            for name in ['ControlLayout.js','ControlCatalog.js','BarOrder.js','BarPreview.js','BarDefaults.js','BarInk.js','BarIslands.js']:
                shutil.copyfile(ROOT/'core'/name,root/'core'/name)
            shutil.copyfile(ROOT/'services/AudioMixerLogic.js',root/'services/AudioMixerLogic.js')
            source=(ROOT/'core/ControlCenter.qml').read_text()
            source='\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell'))
            source=source.replace('Scope {','Item {',1).replace('FileViewError.FileNotFound','2').replace('id: storage','id: storage\n        objectName:"storage"')
            (root/'core/ControlCenter.qml').write_text(source)
            for name in ['SurfaceEdge','ControlTile','ControlGrid','ControlHandle','ControlToolTip','BarReorderItem','BarTile','BarPlate','GlassSurface','MenuSurface','ChoiceChip','DesktopButton','ConfirmButton','SettingsBarPreview','SettingsBarPreviewRow','BarInkLayer','BarInkShader','DeepinControlFace','DeepinCalendar']:
                shutil.copyfile(ROOT/'widgets'/f'{name}.qml',root/'widgets'/f'{name}.qml')
            for name in ['ControlGallery','ControlSettingsPage']:
                shutil.copyfile(ROOT/'panels'/f'{name}.qml',root/'panels'/f'{name}.qml')
            (root/'widgets/BusyCursor.qml').write_text('import QtQuick\nItem { property bool busy }')
            (root/'widgets/BarTooltip.qml').write_text('import QtQuick\nItem { property Item target; property bool hovered; property string text }')
            (root/'core/PwObjectTracker.qml').write_text('import QtQuick\nQtObject { property var objects }')
            (root/'core/FileView.qml').write_text('''import QtQuick
QtObject {
 property string path; property bool blockLoading; property bool atomicWrites; property bool watchChanges; property bool printErrors
 property string written:""; property int writes:0
 signal loaded; signal fileChanged; signal loadFailed(var failure); signal saveFailed
 function text(){if(!written)Qt.callLater(()=>loadFailed(2));return written;}
 function setText(value){written=value;writes++;}
 function reload(){loaded();}
}''')
            definitions={
                'DesktopEntries':'property var applications: ({values:[{id:"first-app",name:"Explorador de temas de Plasma con nombre muy largo",icon:"apps"},{id:"pdfcraft",name:"PdfCraft",icon:"apps"},{id:"dolphin",name:"Dolphin",icon:"apps"}]})' ,
                'Applications':'readonly property var values: DesktopEntries.applications.values;readonly property var entries: values',
                'Pipewire':'property var nodes: ({values:[]})',
                'Mpris':'property var players: ({values:[]})',
                'Paths':'property string controlCenterState:"unused"',
                'DesktopStyle':'property bool bottom:false;property bool kali:false;property bool deepin:false',
                'BarLayout':'''property var snapshot:({});property var previews:({});property bool ready:true;property bool unlocked:false;
 function arrange(keys,side="right",output=""){const field=side==="left"?"leftOrder":"order";return Order.arrange(Order.outputOrder(snapshot,output,side)||snapshot[field]||[],keys);}
 function arrangeOutput(keys,side,output){const saved=Order.outputOrder(snapshot,output,side);return saved?Order.arrange(saved,keys):keys;}
 function resetMonitor(output){const next=Object.assign({},snapshot.monitorOrders);delete next[output];snapshot=Object.assign({},snapshot,{monitorOrders:next});}
 function setUnlocked(value){unlocked=value;}
 function move(key,before,keys,side="right",output=""){if(unlocked)snapshot=Object.assign({},snapshot,{monitorOrders:Order.moveOutput(snapshot,output,side,keys,key,before)});}''',
                'Language':'''property bool english:false;readonly property var locale:Qt.locale(english?"en_GB":"es_PE");function tr(es,en){return english?en:es;}function t(text){return text;}''',
                'Theme':'''property color blue:accent;property color red:"#ff6478";property color background:"#17171a";property color surface:"#25262a";property color surfaceAlt:"#34373e";property color text:"#eeeeee";property color muted:"#acb4c2";property color accent:"#78abff";readonly property color onAccent:Qt.rgba(.09,.09,.1,1);property color accentHover:accent;property color pressed:"#345070";function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a);}''',
                'Appearance':'''function menuFill(h,c){return DesktopStyle.deepin&&h?Theme.accent:c;}function menuInk(h,c){return DesktopStyle.deepin&&h?Theme.onAccent:c;}property bool light:false;property color deepinTop:panel;property color deepinBottom:panel;property color card:panel;property color bar:panel;property int panelRadius:20;property int controlRadius:9;property int barControlHeight:20;property color panel:"#d017171a";property color control:"#282a2d";property color hover:"#34363d";property color pressed:"#454850";property color selection:"#344866";property color sheen:"#505050";property color hairline:"#555555";'''
            }
            for name,body in definitions.items():
                (root/'core'/f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\n'+('import "BarOrder.js" as Order\n' if name=='BarLayout' else '')+'QtObject{'+body+'}')
            (root/'core/qmldir').write_text('\n'.join(f'singleton {name} 1.0 {name}.qml' for name in ['ControlCenter']+list(definitions)))
            (root/'tst_controls.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "widgets"
import "panels"
TestCase {
 id:test
 name:"ControlCenterInteraction";when:windowShown;visible:true
 width:1000;height:650
 property int clicks:0
 property int resizeRequests:0
 property int valueChanges:0
 property int muted:0
 property int opened:0
 property string lastShape:""
 property var storage
 QtObject {
  id:fakeProvider
  function dataFor(id){return ControlCenter.meta(id)||{name:id,icon:"apps",kind:"system"};}
 }
 ControlGrid {
  id:grid;x:550;y:100;width:344;editing:true;provider:fakeProvider
  entries:[{id:"first",shape:"circle"},{id:"second",shape:"circle"}]
 }
 ControlGrid {
  id:shown;width:344;visible:false;provider:fakeProvider
  entries:ControlCenter.panelIds.map(id=>({id,shape:ControlCenter.shape(id)}))
  readonly property var spot:ControlCenter.drag?.landing||null
  movingId:spot?ControlCenter.drag.id:"";movingShape:spot?ControlCenter.shape(ControlCenter.drag.id):"circle";movingBefore:spot?spot.before:""
 }
 ControlTile {
  id:volumeTile;x:100;y:500;width:344;height:80;controlId:"volume";shape:"wide"
  info:({name:"Volume",icon:"volume_up",slider:true,value:50});editing:false
  onValueCommitted:test.valueChanges++
  onTriggered:test.muted++
  onDetailsRequested:test.opened++
  onDragBegin:(item,x,y)=>ControlCenter.beginDrag(controlId,"panel","eDP-1",x,y)
 }
 GlassSurface{id:embeddedSurface;width:200;height:80;visible:false}
 DeepinCalendar{id:calendarDemo;width:580;height:310;visible:false}
 ControlSettingsPage {
  id:settingsPage;width:1000;height:650;visible:false;z:50;provider:fakeProvider
  monitors:[{name:"eDP-1",width:1366,height:768},{name:"HDMI-A-1",width:1920,height:1080}]
 }
 ControlGallery{id:gallery;width:750;height:580;provider:fakeProvider;visible:false;z:10}
 ControlTile {
  id:preview;x:550;y:450;width:116;height:108;controlId:"app:long"
  shape:"square";previewOnly:true
  info:({name:"Explorador de temas de Plasma con nombre muy largo",kind:"app",icon:"apps"})
 }
 QtObject{id:fakeWindow;property Item contentItem:test;property var monitor:({lastIpcObject:{x:1120,y:1080}});property var screen:({name:"eDP-1"})}
 Item {
  id:bar;x:20;y:10;width:500;height:20
  property var barWindow:fakeWindow
  BarReorderItem {
   id:slot;width:28;height:20;column:0;reorderKey:"volume";reorderSurface:bar
   control:BarTile{interactive:true;icon:"palette";onClicked:test.clicks++}
  }
 }
 Flickable { x:80;y:130;width:450;height:350;contentHeight:900
 ControlTile {
  id:tile;x:20;y:20;width:80;height:80;controlId:"bluetooth";shape:"circle"
  info:({name:"Bluetooth",icon:"bluetooth",active:true})
  editing:true
  onTriggered:test.clicks++
  onMenuRequested:test.clicks++
  onResizeRequested:shape=>{test.resizeRequests++;test.lastShape=shape;}
  onDragBegin:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.beginDrag(controlId,"panel","eDP-1",p.x+1120,p.y+1080);tile.editing=true;}
  onDragMove:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.updateDrag(p.x+1120,p.y+1080);}
  onDragEnd:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.finishDrag(p.x+1120,p.y+1080);}
 }
 }
 function initTestCase(){storage=findChild(ControlCenter,"storage");tryCompare(ControlCenter,"ready",true);}
 function init(){DesktopStyle.deepin=false;ControlCenter.cancelDrag();ControlCenter.leftControl=false;ControlCenter.rightControl=false;ControlCenter.snapshot={};ControlCenter.ready=true;ControlCenter.editing=false;BarLayout.unlocked=false;BarLayout.snapshot={};BarLayout.previews={};ControlCenter.regions={};clicks=0;resizeRequests=0;valueChanges=0;muted=0;opened=0;lastShape="";gallery.visible=false;settingsPage.visible=false;tile.controlId="bluetooth";tile.editing=true;grid.entries=[{id:"first",shape:"circle"},{id:"second",shape:"circle"}];}
 function cleanup(){ControlCenter.cancelDrag();wait(5);}
 function test_monitor_compositions_are_independent_and_persist(){
  const untouched=JSON.stringify(ControlCenter.snapshot);ControlCenter.resetMonitorBar("eDP-1");compare(JSON.stringify(ControlCenter.snapshot),untouched);
  const hdmi=ControlCenter.barIdsFor("HDMI-A-1");
  ControlCenter.moveBarControl("eDP-1","screenshot","volume");
  verify(ControlCenter.inBar("screenshot","eDP-1"));verify(!ControlCenter.inBar("screenshot","HDMI-A-1"));
  compare(ControlCenter.barIdsFor("HDMI-A-1"),hdmi);compare(ControlCenter.location("screenshot"),"gallery");
  const ids=ControlCenter.barIdsFor("eDP-1");verify(ids.indexOf("screenshot")<ids.indexOf("volume"));
  ControlCenter.snapshot.unknown="preserved";ControlCenter.moveBarControl("HDMI-A-1","volume","",false);
  verify(ControlCenter.inBar("volume","eDP-1"));verify(!ControlCenter.inBar("volume","HDMI-A-1"));
  const saved=storage.written;storage.reload();verify(ControlCenter.ready);compare(ControlCenter.snapshot.unknown,"preserved");
  compare(ControlCenter.barIdsFor("eDP-1"),ids);
  ControlCenter.resetMonitorBar("eDP-1");verify(!ControlCenter.inBar("screenshot","eDP-1"));
  verify(!ControlCenter.inBar("volume","HDMI-A-1"));
  storage.written=JSON.stringify({version:1,controls:{},monitorBars:{"eDP-1":["volume","volume"]}});storage.reload();verify(!ControlCenter.ready);
  storage.written=saved;storage.reload();verify(ControlCenter.ready);
 }
 function test_monitor_specific_menu_destinations_and_bar_drag(){
  ControlCenter.moveBarControl("eDP-1","screenshot");
  ControlCenter.placeFromMonitor("eDP-1","volume","bar");
  verify(ControlCenter.inBar("volume","eDP-1"));verify(!ControlCenter.panelIds.includes("volume"));verify(ControlCenter.inBar("volume","HDMI-A-1"));
  ControlCenter.placeFromMonitor("eDP-1","volume","panel");
  verify(!ControlCenter.inBar("volume","eDP-1"));verify(ControlCenter.panelIds.includes("volume"));verify(ControlCenter.inBar("volume","HDMI-A-1"));
  ControlCenter.placeFromMonitor("eDP-1","clock","gallery");verify(!ControlCenter.inBar("clock","eDP-1"));verify(ControlCenter.inBar("clock","HDMI-A-1"));
  BarLayout.unlocked=true;ControlCenter.beginDrag("screenshot","bar","eDP-1",1400,1090);
  ControlCenter.finishDrag(1300,1415);wait(5);
  verify(!ControlCenter.inBar("screenshot","eDP-1"));verify(!ControlCenter.inBar("screenshot","HDMI-A-1"));
 }
 function test_deepin_calendar_date_selection_and_month_navigation(){
  calendarDemo.visible=true;calendarDemo.today=new Date(2026,9,30);calendarDemo.month=calendarDemo.today;calendarDemo.selected=calendarDemo.today;
  calendarDemo.shift(1);compare(calendarDemo.month.getMonth(),10);calendarDemo.shift(-1);compare(calendarDemo.month.getMonth(),9);
  waitForPolish(calendarDemo);verify(grabImage(calendarDemo).width===580);calendarDemo.visible=false;
 }
 function test_deepin_bar_hover_uses_its_own_rectangle(){
  const control=slot.control;DesktopStyle.deepin=true;
  mouseMove(control,12,10);tryCompare(control,"hovered",true);
  compare(control.radius,4);verify(!findChild(control,"bar-hover-rim").visible);
  DesktopStyle.deepin=false;compare(control.radius,control.height/2);
  verify(findChild(control,"bar-hover-rim").visible);
 }
 function test_deepin_controls_use_one_neutral_material_and_embedded_surfaces(){
  DesktopStyle.deepin=true;wait(20);waitForPolish(volumeTile);
  const face=findChild(volumeTile,"deepin-control-face");compare(face.color,Appearance.control);
  volumeTile.info=Object.assign({},volumeTile.info,{active:true});compare(face.color,Appearance.control);
  volumeTile.info=Object.assign({},volumeTile.info,{active:false});compare(face.color,Appearance.control);
  embeddedSurface.embedded=false;verify(embeddedSurface.gradient!==null);
  embeddedSurface.embedded=true;compare(embeddedSurface.gradient,null);compare(embeddedSurface.color,Qt.rgba(0,0,0,0));
  embeddedSurface.embedded=false;DesktopStyle.deepin=false;
 }
 function test_deepin_faces_keep_the_volume_slider_gesture(){
  DesktopStyle.deepin=true;wait(20);waitForPolish(volumeTile);
  const face=findChild(volumeTile,"deepin-control-face");verify(!!face && face.visible);compare(face.radius,8);
  const slider=findChild(volumeTile,"deepin-control-slider");verify(!!slider);
  mouseDrag(slider,slider.width*.3,slider.height/2,slider.width*.3,0,Qt.LeftButton);
  verify(valueChanges>0);compare(ControlCenter.drag,null);DesktopStyle.deepin=false;
 }
 function test_settings_gallery_drag_to_monitor_and_between_previews(){
  ControlCenter.snapshot={version:1,controls:{bluetooth:{location:"gallery"}}};
  BarLayout.unlocked=true;
  settingsPage.visible=true;wait(30);waitForPolish(settingsPage);
  const cardA=findChild(settingsPage,"monitor-card-eDP-1"),cardB=findChild(settingsPage,"monitor-card-HDMI-A-1");
  const tile=findChild(settingsPage,"gallery-control-bluetooth");verify(!!tile);
  const end=cardA.mapToItem(tile,cardA.width-24,50);
  mouseDrag(tile,tile.width/2,tile.height/2,end.x-tile.width/2,end.y-tile.height/2,Qt.LeftButton);
  tryVerify(()=>ControlCenter.inBar("bluetooth","eDP-1"));verify(!ControlCenter.inBar("bluetooth","HDMI-A-1"));
  // The bars lay their items out again before the next frame.
  wait(40);waitForPolish(settingsPage);
  const chip=findChild(settingsPage,"monitor-control-eDP-1-bluetooth");verify(!!chip);
  const destination=cardB.mapToItem(chip,cardB.width-24,50);
  mouseDrag(chip,15,15,destination.x-15,destination.y-15,Qt.LeftButton);
  tryVerify(()=>ControlCenter.inBar("bluetooth","HDMI-A-1"));verify(!ControlCenter.inBar("bluetooth","eDP-1"));
  wait(40);waitForPolish(settingsPage);
  const moved=findChild(settingsPage,"monitor-control-HDMI-A-1-bluetooth");
  const back=settingsPage.mapToItem(moved,850,580);
  mouseDrag(moved,15,15,back.x-15,back.y-15,Qt.LeftButton);
  tryVerify(()=>!ControlCenter.inBar("bluetooth","HDMI-A-1"));
  settingsPage.visible=false;
 }
 function test_resetting_a_monitor_asks_first(){
  ControlCenter.moveBarControl("eDP-1","screenshot");settingsPage.visible=true;waitForPolish(settingsPage);wait(30);
  const button=findChild(settingsPage,"monitor-reset-eDP-1");verify(!!button);
  mouseClick(button);mouseClick(button);verify(button.armed);verify(ControlCenter.inBar("screenshot","eDP-1"));
  wait(400);mouseClick(button);verify(!button.armed);verify(!ControlCenter.inBar("screenshot","eDP-1"));
 }
 function test_preview_left_reorder_is_local_locked_and_reorder_only(){
  settingsPage.visible=true;wait(30);waitForPolish(settingsPage);
  const handle=findChild(settingsPage,"preview-item-handle-eDP-1-left:arch");verify(!!handle);
  compare(handle.cursorShape,Qt.ArrowCursor);const before=JSON.stringify(BarLayout.snapshot);
  mouseDrag(handle,10,10,80,0,Qt.LeftButton);compare(JSON.stringify(BarLayout.snapshot),before);
  mouseClick(findChild(settingsPage,"preview-edit-toggle"));verify(BarLayout.unlocked);compare(handle.cursorShape,Qt.OpenHandCursor);
  mousePress(handle,10,10);compare(handle.cursorShape,Qt.OpenHandCursor);
  mouseMove(handle,22,10);compare(handle.cursorShape,Qt.ClosedHandCursor);mouseRelease(handle,22,10);
  wait(20);const source=findChild(settingsPage,"preview-item-handle-eDP-1-left:arch");
  const destination=findChild(settingsPage,"preview-item-handle-eDP-1-left:applications");
  const end=destination.mapToItem(source,1,10);
  mouseDrag(source,10,10,end.x-10,end.y-10,Qt.LeftButton);
  const saved=()=>BarLayout.snapshot.monitorOrders?.["eDP-1"]?.leftOrder??[];
  tryVerify(()=>saved().indexOf("left:arch")>saved().indexOf("left:workspaces"));compare(saved()[1],"left:arch");verify(!BarLayout.snapshot.monitorOrders["HDMI-A-1"]);
  waitForPolish(settingsPage);wait(20);
  const current=JSON.stringify(BarLayout.snapshot),controlState=JSON.stringify(ControlCenter.snapshot);
  const again=findChild(settingsPage,"preview-item-handle-eDP-1-left:arch"),out=settingsPage.mapToItem(again,850,580);
  mouseDrag(again,10,10,out.x-10,out.y-10,Qt.LeftButton);
  compare(JSON.stringify(BarLayout.snapshot),current);compare(JSON.stringify(ControlCenter.snapshot),controlState);
  settingsPage.beginBar({key:"left:arch",name:"Apps"},"eDP-1",settingsPage,100,80);
  BarLayout.setUnlocked(false);compare(settingsPage.drag,null);settingsPage.visible=false;
 }
 function test_preview_context_menu_locks_and_removes_only_controls(){
  settingsPage.visible=true;wait(30);waitForPolish(settingsPage);
  const card=findChild(settingsPage,"monitor-card-eDP-1"),left=findChild(settingsPage,"preview-item-handle-eDP-1-left:arch");
  mouseClick(left,10,10,Qt.RightButton);
  const menu=findChild(card.preview,"preview-context-menu");tryCompare(menu,"visible",true);
  verify(!findChild(card.preview,"preview-context-remove").visible);
  mouseClick(findChild(card.preview,"preview-context-edit"));verify(BarLayout.unlocked);tryCompare(menu,"visible",false);
  const volume=findChild(settingsPage,"preview-item-handle-eDP-1-volume");
  mouseClick(volume,10,10,Qt.RightButton);tryCompare(menu,"visible",true);
  const remove=findChild(card.preview,"preview-context-remove");verify(remove.visible);
  // The menu makes room for the entry a frame after showing it; before that, the click lands outside and closes it.
  tryVerify(()=>menu.contentItem.height>=remove.y+remove.height);
  mouseClick(remove);tryVerify(()=>!ControlCenter.inBar("volume","eDP-1"));verify(ControlCenter.inBar("volume","HDMI-A-1"));settingsPage.visible=false;
 }
 function test_preview_scaled_hit_targets_and_bottom_bar(){
  settingsPage.width=474;settingsPage.visible=true;wait(30);waitForPolish(settingsPage);
  const card=findChild(settingsPage,"monitor-card-eDP-1"),preview=card.preview;
  for(const bottom of [false,true]){
   DesktopStyle.bottom=bottom;waitForPolish(preview);
   const y=bottom?preview.height-16:16;
   verify(preview.target(preview.width-6,y,"right")!==null);
   compare(preview.target(preview.width-6,y,"left"),null);
   compare(preview.target(-1,y,"right"),null);
  }
  DesktopStyle.bottom=false;settingsPage.width=1000;settingsPage.visible=false;
 }
 function test_preview_metadata_refresh_keeps_the_pointer_grab(){
  BarLayout.unlocked=true;settingsPage.visible=true;wait(30);waitForPolish(settingsPage);
  const card=findChild(settingsPage,"monitor-card-eDP-1"),handle=findChild(settingsPage,"preview-item-handle-eDP-1-left:arch");
  mousePress(handle,10,10);
  const changed=card.preview.leftItems.map(e=>Object.assign({},e,{name:e.name+" updated"}));
  BarLayout.previews={"eDP-1":{left:changed}};
  compare(findChild(settingsPage,"preview-item-handle-eDP-1-left:arch"),handle);
  mouseMove(handle,24,10);verify(settingsPage.drag!==null);compare(handle.cursorShape,Qt.ClosedHandCursor);
  settingsPage.cancelDrag();mouseRelease(handle,24,10);wait(20);
  compare(card.preview.leftItems[0].name,changed[0].name);settingsPage.visible=false;
 }
 function test_settings_cancel_and_monitor_unplug_do_not_commit(){
  BarLayout.unlocked=true;
  settingsPage.visible=true;wait(20);
  const before=JSON.stringify(ControlCenter.snapshot);
  settingsPage.begin("bluetooth","eDP-1",settingsPage,200,80);
  settingsPage.monitors=[{name:"HDMI-A-1",width:1920,height:1080}];compare(settingsPage.drag,null);
  compare(JSON.stringify(ControlCenter.snapshot),before);
  settingsPage.monitors=[{name:"eDP-1",width:1366,height:768},{name:"HDMI-A-1",width:1920,height:1080}];
  settingsPage.begin("bluetooth","",settingsPage,200,80);settingsPage.visible=false;compare(settingsPage.drag,null);
 }
 function test_resize_animates_the_same_delegate_and_its_neighbours(){
  wait(260);
  const first=grid.itemFor("first"),second=grid.itemFor("second");
  const oldWidth=first.width,oldX=second.x;
  grid.entries=[{id:"first",shape:"square"},{id:"second",shape:"circle"}];
  compare(grid.itemFor("first"),first);compare(grid.itemFor("second"),second);
  wait(65);verify(first.width>oldWidth&&first.width<168);verify(second.x>oldX&&second.x<176);
  tryCompare(first,"width",168);tryCompare(first,"height",168);tryCompare(second,"x",176);
  grid.entries=[{id:"second",shape:"circle"},{id:"first",shape:"pill"}];
  compare(grid.itemFor("first"),first);compare(grid.itemFor("second"),second);
  tryCompare(first,"height",80);tryCompare(second,"x",0);
 }
 function test_preview_names_are_not_duplicated_inside_small_cards(){
  const title=findChild(preview,"control-title"),icon=findChild(preview,"control-app-icon");
  compare(title.visible,false);
  verify(icon.x>=0&&icon.y>=0&&icon.x+icon.width<=preview.width&&icon.y+icon.height<=preview.height);
 }
 function test_edit_handles_are_opaque_and_tooltips_are_rounded(){
  const remove=findChild(tile,"control-remove");
  compare(remove.background.color.a,1);compare(remove.background.radius,12);
  const tip=findChild(tile,"control-tooltip");
  verify(tip.background.radius>=12);compare(tip.background.color.a,1);
  tip.text="VPN\\nProton VPN";tip.delay=0;tip.visible=true;tip.open();wait(140);verify(tip.visible);compare(tip.opacity,1);verify(tip.width>40&&tip.width<=280&&tip.height>25);
  // CAPTURE_TOOLTIP
  tip.close();
  const resize=findChild(tile,"control-resize-material");
  compare(resize.color.a,1);compare(resize.radius,12);
 }
 function collectNamed(item,name){
  let found=item.objectName===name?[item]:[];
  for(const child of item.children||[])found=found.concat(collectNamed(child,name));
  return found;
 }
 function test_gallery_app_labels_have_their_own_bounded_space(){
  gallery.category="Aplicaciones";gallery.visible=true;wait(30);
  // Ajustes rápidos has its own "Done" button, so its gallery leaves it out.
  const done=findChild(gallery,"control-gallery-done");verify(done.visible);gallery.doneButton=false;verify(!done.visible);gallery.doneButton=true;
  const labels=collectNamed(gallery,"control-gallery-caption");compare(labels.length,4);
  for(const label of labels){verify(label.lineCount<=2);verify(label.y+label.height<=label.parent.height-20);verify(label.width<=label.parent.width);}
  mouseMove(test,980,630);wait(100);
  grid.visible=false;tile.visible=false;preview.visible=false;bar.visible=false;
  // CAPTURE_GALLERY
  grid.visible=true;tile.visible=true;preview.visible=true;bar.visible=true;
  gallery.visible=false;
 }
 function test_plain_bar_click_remains_a_click(){mouseClick(slot,12,10);compare(clicks,1);compare(ControlCenter.drag,null);compare(ControlCenter.location("volume"),"both");}
 function test_gallery_scrolls_with_the_bar_and_the_wheel(){
  gallery.category="all";gallery.visible=true;wait(30);
  const grid=findChild(gallery,"control-gallery-grid"),bar=findChild(gallery,"control-gallery-scroll");
  verify(bar.visible);verify(bar.size<1);compare(grid.contentY,0);
  // The controls stay clear of the bar.
  verify(Math.floor(grid.room/grid.cellWidth+.01)*grid.cellWidth<=bar.x);
  mouseClick(bar,bar.width/2,bar.height-4);tryVerify(()=>grid.atYEnd);
  mouseClick(bar,bar.width/2,4);tryVerify(()=>grid.atYBeginning);
  mousePress(bar,bar.width/2,10);mouseMove(bar,bar.width/2,bar.height/2);verify(grid.contentY>50);
  mouseMove(bar,bar.width/2,0);mouseRelease(bar,bar.width/2,0);tryVerify(()=>grid.atYBeginning);
  for(const x of [grid.cellWidth/2,bar.x+bar.width/2]){
   mouseWheel(grid,x,grid.height/2,0,-240);tryVerify(()=>grid.contentY>50);
   mouseWheel(grid,x,grid.height/2,0,2400);tryVerify(()=>grid.atYBeginning);
  }
  gallery.query="Bluetooth";tryVerify(()=>bar.size>=1);verify(!bar.visible||bar.policy===ScrollBar.AlwaysOff);
  gallery.query="";gallery.visible=false;
 }
 function test_panel_edit_mode_unlocks_bar_and_accepts_gallery_control(){
  ControlCenter.editing=true;compare(BarLayout.unlocked,true);
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24});
  ControlCenter.beginDrag("bluetooth","gallery","eDP-1",1300,1315);ControlCenter.finishDrag(1300,1090);
  tryVerify(()=>ControlCenter.location("bluetooth")==="bar");
  ControlCenter.editing=false;compare(BarLayout.unlocked,false);
 }
 function test_exiting_panel_edit_mode_cancels_deferred_bar_transfer(){
  ControlCenter.editing=true;
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);ControlCenter.finishDrag(1300,1365);
  ControlCenter.editing=false;compare(BarLayout.unlocked,false);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
 }
 function test_escape_finishes_manual_bar_editing(){
  BarLayout.unlocked=true;
  ControlCenter.finishEditing();
  compare(BarLayout.unlocked,false);compare(ControlCenter.editing,false);
 }
 function test_escape_finishes_panel_editing_and_cancels_pending_drop(){
  ControlCenter.editing=true;
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);ControlCenter.finishDrag(1300,1365);
  ControlCenter.finishEditing();wait(10);
  compare(BarLayout.unlocked,false);compare(ControlCenter.editing,false);
  compare(ControlCenter.drag,null);compare(ControlCenter.snapshot,{});
 }
 function test_bar_editing_ends_once_the_bar_is_left_alone(){
  const idle=findChild(ControlCenter,"bar-idle");compare(idle.interval,4000);idle.interval=60;
  ControlCenter.editBar();verify(BarLayout.unlocked);verify(idle.running);
  // On a bar, on the gallery or in the menu it goes on; going from one to the other too.
  ControlCenter.touchBar("bar:eDP-1",true);wait(100);verify(BarLayout.unlocked);
  ControlCenter.touchBar("gallery:eDP-1",true);ControlCenter.touchBar("bar:eDP-1",false);wait(100);verify(BarLayout.unlocked);
  // A control in the hand holds it wherever the pointer is, and so does a pressed item of the bar.
  ControlCenter.beginDrag("bluetooth","bar-gallery","eDP-1",1300,1315);ControlCenter.touchBar("gallery:eDP-1",false);
  wait(100);verify(BarLayout.unlocked);verify(ControlCenter.drag!==null);
  mousePress(slot,12,10);ControlCenter.cancelDrag();mouseMove(slot,12,200);wait(100);verify(BarLayout.unlocked);
  const spy=Qt.createQmlObject('import QtTest; SignalSpy {}',test);
  spy.target=ControlCenter;spy.signalName="editingFinished";
  mouseRelease(slot,12,200);tryCompare(BarLayout,"unlocked",false);
  verify(!ControlCenter.barEditing);compare(spy.count,1);spy.destroy();idle.interval=4000;
 }
 function test_typing_keeps_bar_editing_and_locking_elsewhere_ends_it(){
  const idle=findChild(ControlCenter,"bar-idle");idle.interval=120;
  ControlCenter.editBar();
  for(let i=0;i<4;i++){wait(60);ControlCenter.barActivity();}
  verify(BarLayout.unlocked);BarLayout.setUnlocked(false);verify(!ControlCenter.barEditing);verify(!idle.running);
  idle.interval=4000;
 }
 function test_other_ways_of_editing_do_not_end_by_themselves(){
  const idle=findChild(ControlCenter,"bar-idle");idle.interval=40;
  BarLayout.setUnlocked(true);wait(80);verify(BarLayout.unlocked);
  ControlCenter.editBar();ControlCenter.editing=true;wait(80);verify(ControlCenter.editing);verify(BarLayout.unlocked);
  ControlCenter.editing=false;verify(!BarLayout.unlocked);idle.interval=4000;
 }
 function test_leaving_the_settings_page_locks_the_bars(){
  settingsPage.visible=true;BarLayout.setUnlocked(true);settingsPage.visible=false;verify(!BarLayout.unlocked);
  settingsPage.visible=true;ControlCenter.editing=true;settingsPage.visible=false;verify(BarLayout.unlocked);
 }
 function test_repeated_escape_after_editing_is_a_noop(){
  const spy=Qt.createQmlObject('import QtTest; SignalSpy {}',test);
  spy.target=ControlCenter;spy.signalName="editingFinished";
  ControlCenter.editing=true;ControlCenter.finishEditing();ControlCenter.finishEditing();
  compare(spy.count,1);spy.destroy();
 }
 function test_regular_panel_drag_does_not_unlock_bar_or_enter_edit_mode(){
  ControlCenter.beginDrag("bluetooth","panel","eDP-1",1300,1315);
  compare(ControlCenter.editing,false);compare(BarLayout.unlocked,false);
 }
 function test_locked_bar_drag_does_not_retire_control(){
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  compare(ControlCenter.drag,null);compare(ControlCenter.snapshot,{});
 }
 function test_locked_bar_rejects_direct_drag_even_with_ctrl(){
  ControlCenter.modifier("left",true);
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);
  compare(ControlCenter.drag,null);compare(ControlCenter.snapshot,{});
 }
 function test_locked_bar_rejects_incoming_control(){
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24});
  ControlCenter.beginDrag("bluetooth","panel","eDP-1",1300,1315);ControlCenter.finishDrag(1300,1090);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
  compare(ControlCenter.lastDragEnd.reason,"bar movement locked");
 }
 function test_locking_before_deferred_drop_preserves_control(){
  BarLayout.unlocked=true;
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);
  ControlCenter.finishDrag(1300,1365);BarLayout.unlocked=false;
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
 }
 function test_locked_bar_keeps_shared_control_when_panel_copy_is_dragged_out(){
  ControlCenter.beginDrag("volume","panel","eDP-1",1300,1315);ControlCenter.finishDrag(1300,1365);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
 }
 function test_locked_bar_allows_reordering_shared_control_inside_panel(){
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1215,width:400,height:500});
  ControlCenter.beginDrag("volume","panel","eDP-1",1400,1315);ControlCenter.finishDrag(1400,1265);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.location("volume"),"both");
 }
 function test_edit_cursor_closes_only_after_drag_starts(){
  BarLayout.unlocked=true;
  const handle=findChild(slot,"bar-edit-handle");
  compare(handle.cursorShape,Qt.OpenHandCursor);
  mousePress(slot,12,10);compare(handle.cursorShape,Qt.OpenHandCursor);
  mouseMove(slot,30,10);compare(handle.cursorShape,Qt.ClosedHandCursor);
  mouseRelease(slot,30,10);compare(handle.cursorShape,Qt.OpenHandCursor);
  compare(clicks,0);tryCompare(ControlCenter,"drag",null);
 }
 function test_holding_bar_control_then_moving_outside_keeps_pointer_grab(){
  ControlCenter.editing=true;
  mousePress(slot,12,10);tryVerify(()=>ControlCenter.drag!==null,1500);
  compare(ControlCenter.drag.source,"bar");compare(ControlCenter.drag.id,"volume");
  mouseMove(slot,180,100);
  compare(ControlCenter.drag.x,1320);compare(ControlCenter.drag.y,1190);
  mouseRelease(slot,180,100);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");compare(clicks,0);
 }
 function test_pointer_drop_from_bar_into_quick_settings(){
  ControlCenter.editing=true;
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1165,width:400,height:500});
  mouseDrag(slot,12,10,180,110,Qt.LeftButton,Qt.NoModifier);
  tryVerify(()=>ControlCenter.location("volume")==="panel");
  compare(ControlCenter.lastDragEnd.target,"panel");compare(clicks,0);
 }
 function test_horizontal_drag_is_delivered_to_bar_reorder(){
  BarLayout.unlocked=true;
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24});
  const spy=Qt.createQmlObject('import QtTest; SignalSpy {}',test);
  spy.target=ControlCenter;spy.signalName="barDrop";
  mouseDrag(slot,12,10,130,0,Qt.LeftButton,Qt.NoModifier);
  tryCompare(spy,"count",1);
  compare(spy.signalArguments[0][0],"volume");compare(spy.signalArguments[0][1],"eDP-1");
  compare(ControlCenter.location("volume"),"both");compare(clicks,0);spy.destroy();
 }
 function test_locking_bar_during_pointer_drag_cancels_without_retiring(){
  BarLayout.unlocked=true;
  mousePress(slot,12,10);mouseMove(slot,40,60);
  verify(ControlCenter.drag!==null);
  BarLayout.unlocked=false;mouseRelease(slot,40,60);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
 }
 function test_manual_bar_edit_drops_outside_without_targeting_quick_settings(){
  BarLayout.unlocked=true;
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1215,width:400,height:500});
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);
  verify(ControlCenter.drag.barOnly);compare(ControlCenter.editing,false);
  ControlCenter.finishDrag(1400,1265);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");
 }
 function test_standalone_gallery_only_accepts_the_bar(){
  BarLayout.unlocked=true;
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1215,width:400,height:500});
  ControlCenter.beginDrag("volume","bar-gallery","eDP-1",1400,1265);
  ControlCenter.finishDrag(1400,1265);
  tryCompare(ControlCenter,"drag",null);compare(ControlCenter.snapshot,{});
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24});
  ControlCenter.beginDrag("bluetooth","bar-gallery","eDP-1",1400,1265);
  ControlCenter.finishDrag(1300,1090);
  tryVerify(()=>ControlCenter.location("bluetooth")==="bar");compare(ControlCenter.editing,false);
 }
 function test_plain_bar_drag_retires_control_after_mouse_release(){
  BarLayout.unlocked=true;
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  tryCompare(ControlCenter,"drag",null);tryVerify(()=>ControlCenter.location("volume")==="gallery");compare(clicks,0);
 }
 function test_optional_ctrl_is_still_accepted_without_keyboard_focus(){
  BarLayout.unlocked=true;
  ControlCenter.modifier("left",true);
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");compare(clicks,0);
  ControlCenter.modifier("left",false);compare(ControlCenter.controlHeld,false);
 }
 function test_plain_drag_also_works_in_legacy_bar_reorder_mode(){
  BarLayout.unlocked=true;
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");compare(clicks,0);
 }
 function test_releasing_optional_ctrl_does_not_cancel_the_drag(){
  BarLayout.unlocked=true;
  ControlCenter.modifier("left",true);
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);
  ControlCenter.modifier("left",false);
  verify(ControlCenter.drag!==null);
  ControlCenter.finishDrag(1300,1365);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");
 }
 function test_ctrl_release_after_mouse_release_keeps_the_accepted_drop(){
  BarLayout.unlocked=true;
  ControlCenter.modifier("left",true);
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);
  ControlCenter.finishDrag(1300,1365);ControlCenter.modifier("left",false);
  tryVerify(()=>ControlCenter.location("volume")==="gallery");
 }
 function test_two_control_keys_are_independent(){
  ControlCenter.modifier("left",true);ControlCenter.modifier("right",true);ControlCenter.modifier("left",false);
  verify(ControlCenter.controlHeld);ControlCenter.modifier("right",false);verify(!ControlCenter.controlHeld);
 }
 function test_drag_cancellation_does_not_retire(){
  BarLayout.unlocked=true;
  ControlCenter.beginDrag("volume","bar","eDP-1",1152,1100);
  ControlCenter.finishDrag(1300,1365);ControlCenter.cancelDrag();wait(10);
  compare(ControlCenter.location("volume"),"both");compare(ControlCenter.snapshot,{});
 }
 function test_panel_drag_works_outside_edit_mode_and_does_not_click(){
  tile.controlId="lock";
  tile.editing=false;mouseDrag(tile,35,35,180,140,Qt.LeftButton);
  tryCompare(ControlCenter,"drag",null);tryVerify(()=>ControlCenter.location("lock")==="gallery");compare(clicks,0);
 }
 function test_volume_slider_keeps_its_own_drag_without_moving_the_tile(){
  const slider=findChild(volumeTile,"control-level");
  mouseDrag(slider,slider.width/2,slider.height/2,70,0,Qt.LeftButton);
  compare(ControlCenter.drag,null);compare(ControlCenter.location("volume"),"both");verify(valueChanges>0);
 }
 function part(name){return findChild(volumeTile,name);}
 function test_a_wide_slider_is_a_line_between_two_icons(){
  const plain=volumeTile.info,level=part("control-level"),handle=part("control-level-handle");
  volumeTile.info=({name:"Volume",icon:"volume_down",highIcon:"volume_up",slider:true,value:50,active:true,details:true});
  mouseMove(test,5,300);waitForPolish(volumeTile);
  // The same glass as every other tile.
  compare(part("control-material").color,findChild(tile,"control-material").color);
  verify(!part("control-title").visible);verify(!part("control-badge").visible);tryCompare(handle,"opacity",0);
  const low=part("control-symbol"),high=part("control-high-symbol");
  compare(low.text,"volume_down");compare(high.text,"volume_up");verify(high.visible);
  verify(low.x+low.width<=level.x+level.leftPadding);verify(high.x>=level.x+level.width-level.rightPadding);
  // Both ends and the line share the middle of the tile.
  for(const item of [low,high,level])fuzzyCompare(item.y+item.height/2,volumeTile.height/2,1);
  compare(part("control-level-fill").opacity,1);
  mouseMove(level,level.width/2,level.height/2);tryCompare(handle,"opacity",1);
  mouseClick(volumeTile,24,volumeTile.height/2);compare(muted,1);compare(opened,0);
  mouseClick(volumeTile,volumeTile.width-26,volumeTile.height/2);compare(opened,1);compare(muted,1);
  volumeTile.info=Object.assign({},volumeTile.info,{active:false});compare(part("control-level-fill").opacity,.5);
  volumeTile.shape="square";verify(!high.visible);tryCompare(handle,"opacity",1);
  volumeTile.shape="wide";volumeTile.info=plain;
 }
 function test_the_line_ends_where_the_value_is(){
  const level=part("control-level"),fill=part("control-level-fill"),plain=volumeTile.info;
  for(const [value,share] of [[0,0],[50,.5],[100,1]]){
   volumeTile.info=Object.assign({},plain,{value});fuzzyCompare(fill.width/fill.parent.width,share,.01);
  }
  volumeTile.info=plain;
 }
 function test_other_horizontal_tiles_show_their_state_on_a_disc(){
  tile.editing=false;tile.shape="pill";tile.width=160;wait(260);waitForPolish(tile);
  const badge=findChild(tile,"control-badge");verify(badge.visible);compare(badge.color,Theme.accent);
  fuzzyCompare(badge.y+badge.height/2,tile.height/2,1);
  tile.info=({name:"Bluetooth",icon:"bluetooth",active:false});compare(badge.color,Appearance.hover);
  tile.info=({name:"Bluetooth",icon:"bluetooth",active:true});tile.shape="circle";tile.width=80;verify(!badge.visible);wait(260);
 }
 function test_locked_bar_does_not_reorder_on_a_horizontal_drag(){
  mouseDrag(slot,12,10,100,0,Qt.LeftButton,Qt.NoModifier);
  compare(ControlCenter.drag,null);compare(ControlCenter.location("volume"),"both");
 }
 function test_regular_click_still_activates_a_control(){
  tile.editing=false;mouseClick(tile,35,35);compare(clicks,1);compare(ControlCenter.drag,null);
 }
 function test_panel_drag_works_without_executing_control(){
  tile.controlId="lock";
  mouseDrag(tile,35,35,180,140,Qt.LeftButton);
  tryCompare(ControlCenter,"drag",null);tryVerify(()=>ControlCenter.location("lock")==="gallery");compare(clicks,0);
 }
 function test_drag_to_registered_panel(){
  ControlCenter.editing=true;
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1215,width:400,height:500});
  ControlCenter.beginDrag("volume","bar","eDP-1",1150,1090);ControlCenter.finishDrag(1400,1265);
  tryVerify(()=>ControlCenter.location("volume")==="panel");
 }
 function test_carrying_a_control_shows_its_place_and_drops_it_there(){
  const ids=ControlCenter.panelIds,origin={x:1300,y:1224};
  ControlCenter.setRegion("eDP-1","panel",{x:origin.x,y:origin.y,width:344,height:800});
  ControlCenter.setRegion("eDP-1","grid",{x:origin.x,y:origin.y,width:344,height:800});
  shown.visible=true;
  tryVerify(()=>findChild(shown,"control-material")!==null);
  const preview=findChild(shown,"resize-preview"),mark=findChild(shown,"resize-footprint"),size=findChild(shown,"resize-size");
  const tileOf=id=>shown.itemFor(id),boxOf=id=>shown.arrangement.boxes.find(b=>b.id===id);
  verify(!preview.visible);
  const lock=boxOf("lock"),target=boxOf("microphone"),before=JSON.stringify(ControlCenter.snapshot);
  ControlCenter.beginDrag("lock","panel","eDP-1",origin.x+lock.x+40,origin.y+lock.y+40);
  compare(ControlCenter.dragEffect,"panel");verify(preview.visible);compare(mark.box.x,lock.x);compare(mark.box.y,lock.y);
  compare(mark.x,lock.x);compare(mark.y,lock.y);verify(!size.visible);
  compare(tileOf("lock").opacity,0);
  ControlCenter.updateDrag(origin.x+target.x+40,origin.y+target.y+40);
  // Marked under the pointer; the others give way, and the carried one stays where its grab is.
  compare(mark.box.x,target.x);compare(mark.box.y,target.y);
  tryCompare(mark,"x",target.x);tryCompare(mark,"y",target.y);
  tryVerify(()=>tileOf("microphone").x!==target.x||tileOf("microphone").y!==target.y);
  compare(tileOf("lock").x,lock.x);compare(tileOf("lock").y,lock.y);
  compare(JSON.stringify(ControlCenter.snapshot),before);
  // Outside, everything returns and only the effect is told.
  ControlCenter.updateDrag(1500,900);
  verify(!preview.visible);compare(ControlCenter.dragEffect,"gallery");compare(tileOf("lock").opacity,.3);
  tryVerify(()=>tileOf("microphone").x===target.x&&tileOf("microphone").y===target.y);
  ControlCenter.updateDrag(origin.x+target.x+40,origin.y+target.y+40);
  ControlCenter.finishDrag(origin.x+target.x+40,origin.y+target.y+40);
  tryCompare(ControlCenter,"drag",null);
  compare(boxOf("lock").x,target.x);compare(boxOf("lock").y,target.y);
  compare(tileOf("lock").x,target.x);compare(tileOf("lock").y,target.y);compare(tileOf("lock").opacity,1);
  verify(!preview.visible);compare(ControlCenter.panelIds.length,ids.length);
  shown.visible=false;
 }
 function test_effect_of_letting_go(){
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24});
  ControlCenter.setRegion("eDP-1","panel",{x:1300,y:1224,width:344,height:800});
  ControlCenter.setRegion("eDP-1","grid",{x:1300,y:1224,width:344,height:800});
  compare(ControlCenter.dragEffect,"");
  ControlCenter.beginDrag("volume","panel","eDP-1",1400,1094);compare(ControlCenter.dragEffect,"locked");
  ControlCenter.updateDrag(1000,900);compare(ControlCenter.dragEffect,"locked");
  BarLayout.unlocked=true;compare(ControlCenter.dragEffect,"gallery");
  ControlCenter.updateDrag(1400,1094);compare(ControlCenter.dragEffect,"bar");
  ControlCenter.cancelDrag();
  ControlCenter.beginDrag("screenshot","gallery","eDP-1",1000,900);compare(ControlCenter.dragEffect,"none");
  verify(!ControlCenter.drag.landing);
  ControlCenter.updateDrag(1400,1324);compare(ControlCenter.dragEffect,"panel");compare(ControlCenter.drag.landing.output,"eDP-1");
  ControlCenter.cancelDrag();compare(ControlCenter.dragEffect,"");
 }
 function test_drop_just_below_the_thin_bar_is_accepted(){
  BarLayout.unlocked=true;
  ControlCenter.setRegion("eDP-1","bar",{x:1120,y:1080,width:1366,height:24,dropHeight:36});
  ControlCenter.beginDrag("bluetooth","panel","eDP-1",1300,1315);ControlCenter.finishDrag(1300,1111);
  tryVerify(()=>ControlCenter.location("bluetooth")==="bar");
 }
 function test_drag_to_other_monitor_bar(){
  BarLayout.unlocked=true;
  ControlCenter.setRegion("HDMI-A-1","bar",{x:0,y:0,width:1920,height:24});
  ControlCenter.beginDrag("bluetooth","panel","eDP-1",1300,1315);ControlCenter.finishDrag(1200,12);
  tryVerify(()=>ControlCenter.location("bluetooth")==="bar");
 }
 function test_resize_handle_does_not_start_move(){
  mouseDrag(tile,70,70,85,85,Qt.LeftButton);
  tryCompare(test,"resizeRequests",1);compare(lastShape,"square");compare(ControlCenter.drag,null);compare(clicks,0);
 }
 function test_file_round_trip_and_corruption_preserve_preferences(){
  ControlCenter.move("bluetooth","bar");ControlCenter.resize("bluetooth","pill");
  const saved=storage.written;ControlCenter.snapshot={};storage.reload();
  compare(ControlCenter.location("bluetooth"),"bar");compare(ControlCenter.shape("bluetooth"),"pill");
  storage.written="broken";storage.reload();compare(ControlCenter.ready,false);
  const writes=storage.writes;ControlCenter.move("volume","gallery");compare(storage.writes,writes);
  storage.written=saved;storage.reload();compare(ControlCenter.ready,true);compare(ControlCenter.location("bluetooth"),"bar");
 }
}''')
            if os.environ.get('QS_CONTROL_QA_DIR'):
                import json
                destination=Path(os.environ['QS_CONTROL_QA_DIR'])
                destination.mkdir(parents=True,exist_ok=True)
                fixture=root/'tst_controls.qml'
                fixture.write_text(fixture.read_text().replace('// CAPTURE_GALLERY','grabImage(gallery).save('+json.dumps(str(destination/'gallery.png'))+');').replace('// CAPTURE_TOOLTIP','const shot=grabImage(test);if(shot)shot.save('+json.dumps(str(destination/'tooltip.png'))+');'))
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_controls.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=40)
            self.assertEqual(result.returncode,0,result.stdout+'\n'+result.stderr)

if __name__=='__main__':unittest.main()
