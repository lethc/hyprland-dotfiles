"""Exercise production controls and Ctrl drag under Qt without touching user state."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class ControlCenterTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua'), 'Lua unavailable')
    def test_compositor_modifier_bridge_recovers_missing_release(self):
        source = ROOT.parents[1]/'config/control_center.lua'
        program = r"""
local module = dofile(arg[1])
local physical, bindings, commands = {}, {}, {}
local timer
hl = {
 exec_cmd=function(command) table.insert(commands,command) end,
 is_key_down=function(key) return physical[key] or false end,
 bind=function(key,callback,options)
   assert(options.non_consuming and options.ignore_mods and options.dont_inhibit)
   bindings[key..(options.release and ':up' or ':down')]=callback
 end,
 timer=function(callback,options)
   assert(options.type=='repeat' and options.timeout==40)
   timer={callback=callback,enabled=true,set_enabled=function(self,value)self.enabled=value end}
   return timer
 end,
}
module.setup('qs ')
assert(not timer.enabled and #commands==2)
physical.Control_L=true;bindings['Control_L:down']()
assert(timer.enabled and commands[#commands]=='qs controls modifier left true')
-- Focus changed: no release callback reaches the compositor binding.
physical.Control_L=false;timer.callback()
assert(not timer.enabled and commands[#commands]=='qs controls modifier left false')
physical.Control_L=true;physical.Control_R=true
bindings['Control_L:down']();bindings['Control_R:down']()
physical.Control_L=false;bindings['Control_L:up']()
assert(timer.enabled and commands[#commands]=='qs controls modifier left false')
-- A release callback may run before the compositor updates pressed keys.
bindings['Control_R:up']();assert(timer.enabled)
physical.Control_R=false;timer.callback()
assert(not timer.enabled and commands[#commands]=='qs controls modifier right false')
"""
        result=subprocess.run(['lua','-',str(source)],input=program,capture_output=True,text=True,timeout=5)
        self.assertEqual(result.returncode,0,result.stdout+result.stderr)

    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_pointer_grabs_cancel_persistence_and_control_editing(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for folder in ['core','widgets','services']:(root/folder).mkdir()
            for name in ['ControlLayout.js','ControlCatalog.js']:
                shutil.copyfile(ROOT/'core'/name,root/'core'/name)
            shutil.copyfile(ROOT/'services/AudioMixerLogic.js',root/'services/AudioMixerLogic.js')
            source=(ROOT/'core/ControlCenter.qml').read_text()
            source='\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell'))
            source=source.replace('Scope {','Item {',1).replace('FileViewError.FileNotFound','2').replace('id: storage','id: storage\n        objectName:"storage"')
            (root/'core/ControlCenter.qml').write_text(source)
            for name in ['ControlTile','BarReorderItem','BarTile','GlassSurface','ChoiceChip','DesktopButton']:
                shutil.copyfile(ROOT/'widgets'/f'{name}.qml',root/'widgets'/f'{name}.qml')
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
                'DesktopEntries':'property var applications: ({values:[]})',
                'Pipewire':'property var nodes: ({values:[]})',
                'Mpris':'property var players: ({values:[]})',
                'Paths':'property string controlCenterState:"unused"',
                'BarLayout':'property bool unlocked:false;function move(key,before,keys){}',
                'Language':'''property bool english:false;function tr(es,en){return english?en:es;}function t(text){return text;}''',
                'Theme':'''property color text:"#eeeeee";property color muted:"#acb4c2";property color accent:"#78abff";readonly property color onAccent:Qt.rgba(.09,.09,.1,1);property color accentHover:accent;property color pressed:"#345070";function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a);}''',
                'Appearance':'''property int panelRadius:20;property int controlRadius:9;property int barControlHeight:20;property color panel:"#d017171a";property color control:"#282a2d";property color hover:"#34363d";property color pressed:"#454850";property color selection:"#344866";property color sheen:"#505050";property color hairline:"#555555";'''
            }
            for name,body in definitions.items():
                (root/'core'/f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{'+body+'}')
            (root/'core/qmldir').write_text('\n'.join(f'singleton {name} 1.0 {name}.qml' for name in ['ControlCenter']+list(definitions)))
            (root/'tst_controls.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "widgets"
TestCase {
 id:test
 name:"ControlCenterInteraction";when:windowShown;visible:true
 width:1000;height:650
 property int clicks:0
 property int resizeRequests:0
 property string lastShape:""
 property var storage
 QtObject{id:fakeWindow;property Item contentItem:test;property var monitor:({lastIpcObject:{x:1920,y:515}});property var screen:({name:"eDP-1"})}
 Item {
  id:bar;x:20;y:10;width:500;height:20
  property var barWindow:fakeWindow
  BarReorderItem {
   id:slot;width:28;height:20;column:0;reorderKey:"theme";reorderSurface:bar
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
  onDragBegin:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.beginDrag(controlId,"panel","eDP-1",p.x+1920,p.y+515);}
  onDragMove:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.updateDrag(p.x+1920,p.y+515);}
  onDragEnd:(item,x,y)=>{const p=item.mapToItem(test,x,y);ControlCenter.finishDrag(p.x+1920,p.y+515);}
 }
 }
 function initTestCase(){storage=findChild(ControlCenter,"storage");tryCompare(ControlCenter,"ready",true);}
 function init(){ControlCenter.cancelDrag();ControlCenter.leftControl=false;ControlCenter.rightControl=false;ControlCenter.snapshot={};ControlCenter.ready=true;ControlCenter.editing=false;BarLayout.unlocked=false;ControlCenter.regions={};clicks=0;resizeRequests=0;lastShape="";tile.editing=true;}
 function cleanup(){ControlCenter.cancelDrag();wait(5);}
 function test_plain_bar_click_remains_a_click(){mouseClick(slot,12,10);compare(clicks,1);compare(ControlCenter.drag,null);compare(ControlCenter.location("theme"),"both");}
 function test_ctrl_drag_retires_control_after_mouse_release(){
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.ControlModifier);
  tryCompare(ControlCenter,"drag",null);tryVerify(()=>ControlCenter.location("theme")==="gallery");compare(clicks,0);
 }
 function test_compositor_ctrl_allows_drag_without_qt_keyboard_focus(){
  ControlCenter.modifier("left",true);
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  tryVerify(()=>ControlCenter.location("theme")==="gallery");compare(clicks,0);
  ControlCenter.modifier("left",false);compare(ControlCenter.controlHeld,false);
 }
 function test_ctrl_drag_also_works_in_legacy_bar_reorder_mode(){
  BarLayout.unlocked=true;ControlCenter.modifier("left",true);
  mouseDrag(slot,12,10,150,100,Qt.LeftButton,Qt.NoModifier);
  tryVerify(()=>ControlCenter.location("theme")==="gallery");compare(clicks,0);
 }
 function test_releasing_ctrl_before_the_mouse_cancels_the_drag(){
  ControlCenter.modifier("left",true);
  ControlCenter.beginDrag("theme","bar","eDP-1",1950,525);
  ControlCenter.modifier("left",false);
  compare(ControlCenter.drag,null);
  ControlCenter.finishDrag(2100,800);wait(5);
  compare(ControlCenter.location("theme"),"both");
 }
 function test_ctrl_release_after_mouse_release_keeps_the_accepted_drop(){
  ControlCenter.modifier("left",true);
  ControlCenter.beginDrag("theme","bar","eDP-1",1950,525);
  ControlCenter.finishDrag(2100,800);ControlCenter.modifier("left",false);
  tryVerify(()=>ControlCenter.location("theme")==="gallery");
 }
 function test_two_control_keys_are_independent(){
  ControlCenter.modifier("left",true);ControlCenter.modifier("right",true);ControlCenter.modifier("left",false);
  verify(ControlCenter.controlHeld);ControlCenter.modifier("right",false);verify(!ControlCenter.controlHeld);
 }
 function test_drag_cancellation_does_not_retire(){
  ControlCenter.beginDrag("theme","bar","eDP-1",1952,535);
  ControlCenter.finishDrag(2100,800);ControlCenter.cancelDrag();wait(10);
  compare(ControlCenter.location("theme"),"both");compare(ControlCenter.snapshot,{});
 }
 function test_panel_drag_works_without_executing_control(){
  mouseDrag(tile,35,35,180,140,Qt.LeftButton);
  tryCompare(ControlCenter,"drag",null);tryVerify(()=>ControlCenter.location("bluetooth")==="gallery");compare(clicks,0);
 }
 function test_drag_to_registered_panel(){
  ControlCenter.setRegion("eDP-1","panel",{x:2100,y:650,width:400,height:500});
  ControlCenter.beginDrag("theme","bar","eDP-1",1950,525);ControlCenter.finishDrag(2200,700);
  tryVerify(()=>ControlCenter.location("theme")==="panel");
 }
 function test_drag_to_other_monitor_bar(){
  ControlCenter.setRegion("HDMI-A-1","bar",{x:0,y:0,width:1920,height:24});
  ControlCenter.beginDrag("bluetooth","panel","eDP-1",2100,750);ControlCenter.finishDrag(1200,12);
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
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_controls.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=40)
            self.assertEqual(result.returncode,0,result.stdout+'\n'+result.stderr)

if __name__=='__main__':unittest.main()
