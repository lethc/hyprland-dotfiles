"""Exercise real context-menu widgets, palette contrast and legacy isolation."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class DeepinMenuTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_hover_actions_geometry_and_other_profiles(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['core', 'widgets', 'panels']:
                (root / name).mkdir()
            for name in ['GlassSurface', 'MenuSurface', 'SurfaceEdge', 'DeepinMenuItem', 'ControlToolTip', 'BarReveal']:
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            shutil.copyfile(ROOT / 'core/Appearance.qml', root / 'core/Appearance.qml')
            for name in ['BarAppMenu', 'BarSettingsMenu']:
                source = (ROOT / f'panels/{name}.qml').read_text().replace('import Quickshell\n', '')
                source = '\n'.join(line for line in source.splitlines() if not line.strip().startswith('anchor.'))
                (root / f'panels/{name}.qml').write_text(source)
            for stub in ['PopupWindow', 'AnimatedPopup']:
                (root / f'panels/{stub}.qml').write_text('''import QtQuick
Item {
 property color color; property bool grabFocus
 property QtObject anchor: QtObject {
  property var window
  property QtObject rect: QtObject { property real x; property real y }
 }
}''')
            definitions = {
                'DesktopStyle': '''property string styleName:"deepin"
 readonly property bool kali:styleName==="kali";property bool deepin:styleName==="deepin"
 readonly property bool bottom:["deepin","bottom"].includes(styleName)
 readonly property var profile:({barHeight:52,controlHeight:32,panelOpacity:.9,panelRadius:12,controlRadius:6})
 function popupY(h,menu,gap){return bottom?-menu-gap:h+gap;}''',
                'Theme': '''property string mode:"dark";property color background:"#16171a"
 property color surfaceAlt:"#34373e";property color text:"#eeeeee";property color muted:"#acb4c2"
 property color accent:"#024cca";property var colors:({onAccent:"#ffffff"});readonly property color onAccent:colors.onAccent;property color red:"#ff6478"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a);}''',
                'Language': 'function t(s){return s;}function tr(es,en){return en;}',
                'AppearanceSettings': '''property bool ready:true;property string error:""
 property string barMaterial:"glass";function setBarMaterial(s){}''',
                'BarLayout': '''property bool ready:true;property bool unlocked:false;property string error:""
 function resetMonitor(s){}function resetOrder(){}function setUnlocked(s){}''',
                'ControlCenter': '''property var touches:({});property int finished:0
 function resetMonitorBar(s){}function touchBar(name,on){touches[name]=on;}function finishEditing(){finished++;}''',
            }
            for name, body in definitions.items():
                (root / f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {' + body + '}')
            (root / 'core/qmldir').write_text('\n'.join(f'singleton {n} 1.0 {n}.qml' for n in [*definitions, 'Appearance']))
            fixture = '''pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtTest
import "core"
import "widgets"
import "panels"
TestCase {
 id:test;name:"DeepinContextMenus";when:windowShown;width:800;height:600;visible:true
 property int triggered:0
 property int edits:0
 Item {id:bar;width:800;height:52;property var screen:({name:"test",height:600})}
 Action {id:openAction;property bool available:true;text:"Open";onTriggered:test.triggered++}
 Action {id:unpinAction;property bool available:true;text:"Undock";onTriggered:test.triggered++}
 Action {id:unavailable;property bool available:false;text:"Hidden action"}
 Action {id:disabled;property bool available:true;text:"Disabled action";enabled:false;onTriggered:test.triggered++}
 BarAppMenu {id:menu;barWindow:bar;actions:[openAction,unavailable,disabled,unpinAction];x:300;y:40}
 BarSettingsMenu {id:barMenu;barWindow:bar;x:20;y:40;onEditRequested:test.edits++}
 MenuSurface {id:surface;width:180;height:70;visible:false}
 ControlToolTip {id:tip;text:"Browser"}
 function label(node,text){
  if(node.text===text && node.textFormat!==undefined)return node;
  for(const child of node.children||[]){const found=label(child,text);if(found)return found;}
  return null;
 }
 function row(text){const t=label(menu,text);verify(!!t,text);return t.parent;}
 function init(){
  DesktopStyle.styleName="deepin";Theme.mode="dark";Theme.background="#16171a";Theme.text="#eeeeee";
  Theme.accent="#024cca";test.triggered=0;
 }
 function cleanup(){menu.visible=false;barMenu.visible=false;mouseMove(test,790,590);wait(10);}
 function test_light_dark_solid_selection_and_native_actions(){
  for(const mode of ["light","dark"]){
   Theme.mode=mode;Theme.background=mode==="light"?"#f7f8fa":"#16171a";
   Theme.text=mode==="light"?"#1e2025":"#eeeeee";
   Theme.accent=mode==="light"?"#1f6ee7":"#024cca";
   menu.visible=true;waitForPolish(menu);wait(20);
   const open=row("Open");mouseMove(open,40,12);
   tryCompare(open,"highlighted",true);
   compare(open.height,26);compare(open.background.color,Theme.accent);compare(open.contentItem.color,Appearance.menuAccentInk);
   compare(row("Hidden action").height,0);verify(!row("Disabled action").enabled);
   verify(menu.implicitHeight<100);verify(DesktopStyle.popupY(bar.height,menu.implicitHeight,6)<0);
   mouseClick(row("Disabled action"),40,12);compare(test.triggered,mode==="light"?0:1);verify(menu.visible);
   mouseClick(open,40,12);tryCompare(menu,"visible",false);
   compare(test.triggered,mode==="light"?1:2);
  }
 }
 function test_bar_context_all_groups_use_contrasting_selection(){
  for(const text of ["Settings…","Gradient"]){
   barMenu.visible=true;waitForPolish(barMenu);
   const t=label(barMenu,text);verify(!!t,text);
   mouseMove(t.parent,45,13);wait(20);
   compare(t.parent.color,Theme.accent);compare(t.color,Appearance.menuAccentInk);
  }
 }
 function test_one_entry_starts_and_finishes_editing_the_bar(){
  barMenu.visible=true;waitForPolish(barMenu);compare(ControlCenter.touches["menu:test"],true);
  verify(!label(barMenu,"Finish editing"));verify(!label(barMenu,"Allow moving items"));verify(!label(barMenu,"Reset order"));verify(!label(barMenu,"Add controls to menu bar…"));
  mouseClick(label(barMenu,"Edit the bar…").parent,45,13);tryCompare(test,"edits",1);
  verify(!barMenu.visible);compare(ControlCenter.touches["menu:test"],false);
  BarLayout.unlocked=true;barMenu.visible=true;waitForPolish(barMenu);wait(30);verify(!label(barMenu,"Edit the bar…"));
  mouseClick(label(barMenu,"Finish editing").parent,45,13);tryCompare(ControlCenter,"finished",1);
  compare(test.edits,1);BarLayout.unlocked=false;
 }
 function test_kali_compact_corners_and_contrasting_menu_rows(){
  DesktopStyle.styleName="kali";
  compare(surface.radius,6);compare(surface.edgeStrength,.4);verify(surface.gradient===null);
  verify(DesktopStyle.popupY(bar.height,menu.implicitHeight,6)>0);
  for(const mode of ["light","dark"]){
   Theme.mode=mode;Theme.background=mode==="light"?"white":"#23252e";Theme.accent="#2777ff";mouseMove(test,790,590);
   menu.visible=true;waitForPolish(menu);wait(10);mouseMove(row("Open"),40,12);tryCompare(row("Open"),"highlighted",true);
   compare(row("Open").background.color,Theme.accent);
   compare(row("Open").contentItem.color,Appearance.menuAccentInk);
   compare(row("Open").background.radius,3);
   menu.visible=false;
  }
 }
 function test_legacy_profiles_keep_original_materials(){
  for(const style of ["current","bottom"]){
   DesktopStyle.styleName=style;compare(surface.radius,12);compare(surface.edgeStrength,1);
   compare(surface.color,Appearance.panel);verify(surface.gradient===null);
   compare(Appearance.menuFill(true,Appearance.hover),Appearance.hover);
   compare(Appearance.menuInk(true,Theme.text),Theme.text);compare(tip.padding,10);
   menu.visible=true;waitForPolish(menu);compare(row("Open").height,30);menu.visible=false;
  }
  DesktopStyle.styleName="deepin";compare(surface.radius,8);verify(surface.gradient!==null);
  compare(surface.edgeStrength,.6);compare(tip.padding,6);
 }
 function test_arrows_skip_hidden_and_disabled_actions(){
  menu.visible=true;waitForPolish(menu);wait(10);
  keyClick(Qt.Key_Up);tryCompare(row("Undock"),"activeFocus",true);
  keyClick(Qt.Key_Down);tryCompare(row("Open"),"activeFocus",true);
  keyClick(Qt.Key_Down);compare(row("Undock").activeFocus,true);
  keyClick(Qt.Key_Space);tryCompare(menu,"visible",false);compare(test.triggered,1);
 }
 function test_escape_closes_the_native_popup(){
  menu.visible=true;waitForPolish(menu);menu.children[0].forceActiveFocus();
  keyClick(Qt.Key_Escape);tryCompare(menu,"visible",false);
 }
 // CAPTURE
}
'''
            capture = os.environ.get('QS_MENU_QA_DIR')
            if capture:
                destination = Path(capture)
                destination.mkdir(parents=True, exist_ok=True)
                import json
                fixture = fixture.replace('// CAPTURE', '''function test_visual_samples(){
 for(const mode of ["light","dark"]){
  Theme.mode=mode;Theme.background=mode==="light"?"#f7f8fa":"#16171a";
  Theme.text=mode==="light"?"#1e2025":"#eeeeee";Theme.accent=mode==="light"?"#1f6ee7":"#024cca";
  barMenu.visible=true;waitForPolish(barMenu);mouseMove(label(barMenu,"Gradient").parent,45,13);wait(80);
  grabImage(barMenu).save(''' + json.dumps(str(destination)) + '''+"/"+mode+".png");
 }
}''')
            (root / 'tst_menus.qml').write_text(fixture)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_menus.qml')], env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, text=True, capture_output=True, timeout=25)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('ReferenceError', result.stdout + result.stderr)

    def test_taskbar_menu_is_a_popup_window_in_every_style(self):
        # An in-bar Popup is clipped to the bar's height: only one row showed.
        source = (ROOT / 'modules/bar/BottomTasks.qml').read_text()
        self.assertNotRegex(source, r'(?m)^\s*Menu \{')
        self.assertNotIn('Popup.Item', source)
        self.assertIn('BarAppMenu {', source)
        right_click = source[source.index('Qt.RightButton) {'):source.index('return;', source.index('Qt.RightButton) {'))]
        self.assertIn('appMenu.visible = true', right_click)
        self.assertNotIn('DesktopStyle.deepin', right_click)

    def test_deepin_arrow_only_folds_tray_icons(self):
        source = (ROOT / 'modules/bar/StatusModules.qml').read_text()
        show = source[source.index('function showControl'):source.index('\n', source.index('function showControl'))]
        extra = source[source.index('readonly property var extraControls'):source.index('\n', source.index('readonly property var extraControls'))]
        # Controls never depend on the arrow or the style.
        for line in (show, extra):
            self.assertNotIn('trayFolded', line)
            self.assertNotIn('deepin', line.lower())
        # Collapsed, every tray icon is hidden; expanded, all of them show.
        self.assertIn('DesktopStyle.deepin ? deepinExpanded :', source)
        self.assertIn('visible: status.trayShown && !Defaults.trayHidden(modelData)', source)
        self.assertIn('Defaults.foldTray(controlKeys, trayShown)', source)
        bar = (ROOT / 'modules/bar/BarWindow.qml').read_text()
        self.assertIn('visible:DesktopStyle.deepin && SystemTray.items.values.length > 0', bar)

if __name__ == '__main__':
    unittest.main()
