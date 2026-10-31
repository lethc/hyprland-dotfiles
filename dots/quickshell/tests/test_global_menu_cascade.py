"""Keep real cascade delegates alive across submenu and D-Bus tree updates."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class GlobalMenuCascadeTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_existing_columns_and_rows_survive_submenu_refresh(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for name in ['modules/bar','core','widgets']:(root/name).mkdir(parents=True)
            for name in ['GlobalMenuPopup','GlobalMenuColumn']:
                source=(ROOT/f'modules/bar/{name}.qml').read_text()
                source='\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell') and not line.strip().startswith('anchor.'))
                (root/f'modules/bar/{name}.qml').write_text(source)
            (root/'modules/bar/PopupWindow.qml').write_text('''import QtQuick
Item {
 property color color;property bool grabFocus;property QtObject mask
 property QtObject anchor:QtObject {property Item window;property QtObject rect:QtObject {property real x;property real y}}
}''')
            (root/'modules/bar/Region.qml').write_text('import QtQuick\nQtObject {property Item item}')
            (root/'modules/bar/HyprlandFocusGrab.qml').write_text('import QtQuick\nQtObject {property var windows;property bool active;signal cleared}')
            (root/'widgets/AppIcon.qml').write_text('import QtQuick\nItem {property string iconSource}')
            (root/'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem {property real radius}')
            defs={
                'DesktopStyle':'property bool kali:false;property bool bottom:false',
                'Language':'function t(s){return s;}',
                'Quickshell':'function iconPath(s,missing){return "";}',
                'Theme':'property color text:"white";property color muted:"grey";property color accent:"blue";readonly property color onAccent:Qt.rgba(1,1,1,1)',
                'Appearance':'property color panel:"#222222";property color hairline:"grey";property color divider:"grey"'
            }
            for name,body in defs.items():(root/f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {'+body+'}')
            (root/'core/qmldir').write_text('\n'.join(f'singleton {name} 1.0 {name}.qml' for name in defs))
            (root/'tst_cascade.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "modules/bar"
TestCase {
 id:test;name:"StableGlobalMenuCascade";when:windowShown;width:1300;height:900;visible:true
 Item {id:bar;width:1300;height:24;property var screen:({height:900})}
 QtObject {
  id:menus
  property var items:[];property int token:1;property string address:"0x123";property bool available:true
  property var requests:[]
  function request(action,id){requests=requests.concat([{action,id}]);}
 }
 GlobalMenuPopup {id:popup;barWindow:bar;menus:menus}
 function item(id,label,children){return {id,label,enabled:true,separator:false,submenu:!!children,children:children||[],shortcut:"",icon:"",checked:false,toggle:""};}
 function tree(){return [item(1,"Preferences",[item(2,"Window colour scheme",[item(3,"Default"),item(4,"More",[item(5,"Nested option")])]),item(6,"Another branch",[item(7,"Other")]),item(8,"Leaf")])];}
 function column(depth){return findChild(popup,"global-menu-column-"+depth);}
 function row(parent,id){return findChild(parent,"global-menu-row-"+id);}
 function init(){menus.items=tree();menus.requests=[];popup.openMenu(menus.items[0],20);wait(1);}
 function cleanup(){popup.visible=false;wait(1);}
 function test_opening_nested_levels_keeps_all_ancestors(){
  const parent=column(0),branch=row(parent,2);
  popup.select(0,menus.items[0].children[0],32);wait(1);
  compare(column(0),parent);compare(row(parent,2),branch);verify(column(1)!==null);
  const child=column(1),childRow=row(child,4);
  popup.select(1,menus.items[0].children[0].children[1],60);wait(1);
  compare(column(0),parent);compare(column(1),child);compare(row(child,4),childRow);verify(column(2)!==null);
 }
 function test_hover_opens_nested_branches_without_recreating_parent(){
  const parent=column(0),branch=row(parent,2);
  waitForPolish(popup);mouseMove(test,1250,850);wait(20);mouseMove(branch,40,12);
  const hit=branch.children.find(c=>c.containsMouse!==undefined);
  verify(hit.containsMouse,JSON.stringify({popup:[popup.width,popup.height],branch:[branch.width,branch.height,branch.visible],point:branch.mapToItem(test,40,12),hit:hit.enabled}));
  tryVerify(()=>column(1)!==null,1000);
  compare(column(0),parent);compare(row(parent,2),branch);
  const child=column(1),nested=row(child,4);
  waitForPolish(popup);mouseMove(nested,40,12);tryVerify(()=>column(2)!==null,1000);
  compare(column(0),parent);compare(column(1),child);compare(row(child,4),nested);
  mouseMove(test,1250,850);
 }
 function test_dbus_snapshot_refresh_keeps_columns_rows_and_selection(){
  popup.select(0,menus.items[0].children[0],32);wait(1);
  const parent=column(0),branch=row(parent,2),child=column(1),leaf=row(child,3);
  const snapshot=JSON.parse(JSON.stringify(menus.items));snapshot[0].children[0].children[0].label="Updated default";menus.items=snapshot;wait(1);
  compare(column(0),parent);compare(row(parent,2),branch);compare(column(1),child);compare(row(child,3),leaf);
  compare(leaf.modelData.label,"Updated default");compare(parent.selectedId,2);verify(popup.visible);
 }
 function test_switching_branches_reuses_child_column(){
  popup.select(0,menus.items[0].children[0],32);wait(1);const parent=column(0),child=column(1);
  popup.select(0,menus.items[0].children[1],60);wait(1);
  compare(column(0),parent);compare(column(1),child);verify(row(child,7)!==null);
  compare(popup.expandedIds,[6]);verify(menus.requests.some(r=>r.action==="close"&&r.id===2));
 }
 function test_insertion_and_reorder_keep_surviving_rows(){
  const parent=column(0),a=row(parent,2),b=row(parent,6);
  const snapshot=tree();snapshot[0].children=[snapshot[0].children[1],item(9,"Inserted"),snapshot[0].children[0]];menus.items=snapshot;wait(1);
  compare(column(0),parent);compare(row(parent,2),a);compare(row(parent,6),b);verify(row(parent,9)!==null);compare(row(parent,8),null);
 }
 function test_large_submenu_retains_scroll_position_on_data_refresh(){
  const snapshot=tree();snapshot[0].children[0].children=Array.from({length:80},(_,i)=>item(100+i,"Theme "+i));menus.items=snapshot;
  popup.select(0,menus.items[0].children[0],32);wait(1);
  const child=column(1),scroll=findChild(child,"global-menu-scroll");scroll.contentY=300;wait(1);
  menus.items=JSON.parse(JSON.stringify(menus.items));wait(1);
  compare(column(1),child);compare(findChild(child,"global-menu-scroll"),scroll);compare(scroll.contentY,300);
 }
 function test_session_identity_change_still_closes_menu(){menus.token++;compare(popup.visible,false);}
}
''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_cascade.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=30)
            self.assertEqual(result.returncode,0,result.stdout+'\n'+result.stderr)

if __name__=='__main__':unittest.main()
