"""Render and interact with the real personalisation page and style previews."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class PersonalizationTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_cards_search_navigation_and_light_dark_materials(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for folder in ['panels','widgets','core']:(root/folder).mkdir()
            for name in ['DesktopPersonalization','BarDefaultsPage']:shutil.copyfile(ROOT/'panels'/f'{name}.qml',root/'panels'/f'{name}.qml')
            for name in ['DesktopStyleCard','DesktopButton','DesktopSwitch','WindowResizeHandles']:
                shutil.copyfile(ROOT/'widgets'/f'{name}.qml',root/'widgets'/f'{name}.qml')
            (root/'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem{property real radius:0;property real strength:1}')
            defs={
                'Theme':'''property string mode:"dark"
 readonly property color background:mode==="light"?"#f5f5f7":"#16171a"
 readonly property color text:mode==="light"?"#202124":"#f2f3f5"
 readonly property color muted:mode==="light"?"#556070":"#a0acba"
 readonly property color surface:mode==="light"?"white":"#252830"
 readonly property color surfaceAlt:mode==="light"?"#e7eaf0":"#343846"
 property color accent:"#1f6ee7";property color blue:"#4e89d6";property color purple:"#7655a9"
 readonly property color onAccent:Qt.rgba(1,1,1,1);property color pressed:"#1556af";property color accentHover:"#367cde"
 property bool busy:false;property string error:"";property color red:"red";property bool automatic:false;property string displayName:"Test palette"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a)}''',
                'Appearance':'''readonly property bool light:Theme.mode==="light"
 property int controlRadius:8;property color menuAccentInk:"white"
 readonly property color hover:Theme.alpha(Theme.text,.1)
 readonly property color control:Theme.alpha(Theme.text,.06)
 readonly property color pressed:Theme.alpha(Theme.text,.17)
 readonly property color hairline:Theme.alpha(Theme.text,.15)
 readonly property color divider:Theme.alpha(Theme.text,.1)''',
                'AppearanceSettings':'''property string desktopStyle:"current";property bool ready:true
 property string desktopPaletteMode:"original"
 function setDesktopPaletteMode(value){desktopPaletteMode=value}
 function setDesktopStyle(value){if(ready && ["current","bottom","deepin","kali"].includes(value))desktopStyle=value}''',
                'DesktopStyle':'readonly property bool kali:AppearanceSettings.desktopStyle==="kali";property bool deepin:AppearanceSettings.desktopStyle==="deepin"',
                'Language':'''property bool english:false;function tr(es,en){return english?en:es}'''
            }
            for name,body in defs.items():
                (root/'core'/f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nimport "."\nQtObject{'+body+'}')
            (root/'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in defs))
            (root/'tst_personalization.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "panels"
import "widgets"
TestCase {
 id:test;name:"Personalization";when:windowShown;visible:true;width:900;height:640
 Rectangle{anchors.fill:parent;color:Theme.background}
 QtObject{id:desktopStore;property bool preferencesReady:true;property bool enabled:true;function setEnabled(value){enabled=value}}
 DesktopPersonalization{id:page;anchors.fill:parent;desktopFiles:desktopStore;onPersonalizationRequested:{controlsActive=false;desktopActive=false;barActive=false}onDesktopRequested:desktopActive=true;onBarRequested:barActive=true}
 Item{id:controlsContent;parent:page.contentItem;anchors.fill:parent;visible:page.controlsActive}
 QtObject{id:nativeWindow;property var edges:[];function startSystemResize(edge){edges=edges.concat([edge])}}
 WindowResizeHandles{anchors.fill:parent;window:nativeWindow}
 SignalSpy{id:moved;target:page;signalName:"moveRequested"}
 SignalSpy{id:colors;target:page;signalName:"colorsRequested"}
 SignalSpy{id:controls;target:page;signalName:"controlsRequested"}
 SignalSpy{id:closed;target:page;signalName:"closeRequested"}
 SignalSpy{id:barEdits;target:page;signalName:"barEditRequested"}
 function init(){page.controlsActive=false;page.desktopActive=false;page.barActive=false;page.barReport=[];barEdits.clear();desktopStore.enabled=true;desktopStore.preferencesReady=true;test.width=900;test.height=640;Language.english=false;Theme.mode="dark";AppearanceSettings.ready=true;AppearanceSettings.desktopStyle="current";findChild(page,"personalization-search").clear();colors.clear();controls.clear();closed.clear();moved.clear();nativeWindow.edges=[];wait(20);waitForPolish(page);}
 function test_cards_switch_by_mouse_and_keyboard(){
  const current=findChild(page,"desktop-style-current"),bottom=findChild(page,"desktop-style-bottom");
  verify(current.selected);verify(!bottom.selected);verify(current.width>200);verify(bottom.x>current.x);
  mouseClick(bottom);compare(AppearanceSettings.desktopStyle,"bottom");verify(bottom.selected);
  mouseClick(findChild(page,"desktop-style-deepin"));compare(AppearanceSettings.desktopStyle,"deepin");
  const scroll=findChild(page,"personalization-scroll").contentItem;
  scroll.contentY=100;waitForPolish(page);
  mouseClick(findChild(page,"desktop-style-kali"));compare(AppearanceSettings.desktopStyle,"kali");wait(30);waitForPolish(page);
  scroll.contentY=scroll.contentHeight-scroll.height;waitForPolish(page);
  mouseClick(findChild(page,"desktop-palette-shared"));compare(AppearanceSettings.desktopPaletteMode,"shared");
  scroll.contentY=0;waitForPolish(page);
  current.forceActiveFocus();keyClick(Qt.Key_Space);compare(AppearanceSettings.desktopStyle,"current");
  AppearanceSettings.ready=false;mouseClick(bottom);compare(AppearanceSettings.desktopStyle,"current");
 }
 function test_native_move_and_resize_requests(){
  const header=findChild(page,"desktop-settings-titlebar");
  mousePress(header,100,24);compare(moved.count,1);mouseRelease(header,100,24);
  const edges=[Qt.LeftEdge,Qt.RightEdge,Qt.TopEdge,Qt.BottomEdge,Qt.TopEdge|Qt.LeftEdge,Qt.TopEdge|Qt.RightEdge,Qt.BottomEdge|Qt.LeftEdge,Qt.BottomEdge|Qt.RightEdge];
  for(const edge of edges){const grip=findChild(test,"resize-edge-"+edge);verify(grip.width>0 && grip.height>0);mouseClick(grip);compare(nativeWindow.edges[nativeWindow.edges.length-1],edge);}
  compare(nativeWindow.edges.length,8);
 }
 function test_search_filters_and_recovers(){
  const input=findChild(page,"personalization-search");
  input.text="inferior";tryCompare(page,"filteredStyles",[page.styles[1]]);
  input.text="no such theme";compare(page.filteredStyles.length,0);
  input.clear();compare(page.filteredStyles.length,4);
  Language.english=true;input.text="bottom";compare(page.filteredStyles.length,1);
 }
 function test_navigation_and_close(){
  mouseClick(findChild(page,"desktop-nav-colors"));compare(colors.count,1);
  const scroller=findChild(page,"personalization-scroll").contentItem;
  scroller.contentY=Math.max(0,scroller.contentHeight-scroller.height);waitForPolish(page);
  mouseClick(findChild(page,"personalization-controls"));compare(controls.count,1);
  mouseClick(findChild(page,"desktop-settings-close"));compare(closed.count,1);
 }
 function test_controls_keep_sidebar_and_selected_navigation(){
  page.controlsActive=true;waitForPolish(page);
  const nav=findChild(page,"desktop-nav-controls"),personal=findChild(page,"desktop-nav-personalization");
  verify(nav.visible);verify(personal.visible);verify(controlsContent.visible);
  compare(nav.background.color,Theme.accent);verify(!findChild(page,"desktop-style-current").visible);
  compare(controlsContent.width,page.width-page.sidebarWidth);
  mouseClick(personal);verify(!page.controlsActive);verify(!controlsContent.visible);verify(findChild(page,"desktop-style-current").visible);
 }
 function test_desktop_page_toggles_the_desktop(){
  const nav=findChild(page,"desktop-nav-desktop"),card=findChild(page,"desktop-page"),toggle=findChild(page,"desktop-enabled-switch");
  verify(nav.visible);verify(!card.visible);
  mouseClick(nav);verify(page.desktopActive);waitForPolish(page);
  verify(card.visible);compare(nav.background.color,Theme.accent);verify(!findChild(page,"desktop-style-current").visible);
  verify(toggle.checked);mouseClick(toggle);verify(!desktopStore.enabled);verify(!toggle.checked);
  mouseClick(toggle);verify(desktopStore.enabled);
  desktopStore.preferencesReady=false;verify(!toggle.enabled);mouseClick(toggle);verify(desktopStore.enabled);
  desktopStore.enabled=false;verify(!toggle.checked);
  mouseClick(findChild(page,"desktop-nav-personalization"));verify(!page.desktopActive);verify(!card.visible);verify(findChild(page,"desktop-style-current").visible);
 }
 function test_bar_defaults_page_lists_defaults_and_changes(){
  const nav=findChild(page,"desktop-nav-bar"),barPage=findChild(page,"bar-defaults-page");
  verify(nav.visible);verify(!barPage.visible);
  const material={target:"appearance",key:"barMaterial",type:"choice",value:"transparent",defaultRaw:"standard",options:[{value:"standard",label:"Estándar"},{value:"transparent",label:"Transparente con blur"},{value:"clear",label:"Transparente sin blur"}]};
  const bold={target:"appearance",key:"workspaceNameBold",type:"toggle",value:true,defaultRaw:true,options:[]};
  page.barReport=[{id:"bar",title:"Apariencia de la barra",rows:[{id:"barMaterial",label:"Material",defaultValue:"Estándar",currentValue:"Transparente con blur",changed:true,edit:material}]},
                  {id:"arch",title:"Logo de Arch",rows:[{id:"archLogoMode",label:"Color",defaultValue:"Seguir el tema",currentValue:"Seguir el tema",changed:false,edit:null},
                                                        {id:"workspaceNameBold",label:"Negrita",defaultValue:"Sí",currentValue:"Sí",changed:false,edit:bold}]}];
  mouseClick(nav);verify(page.barActive);waitForPolish(page);
  verify(barPage.visible);compare(nav.background.color,Theme.accent);verify(!findChild(page,"desktop-style-current").visible);verify(!findChild(page,"desktop-page").visible);
  compare(barPage.changedCount,1);verify(findChild(barPage,"bar-defaults-count").text.startsWith("1 opción"));
  verify(findChild(barPage,"bar-defaults-row-archLogoMode").visible);
  verify(findChild(barPage,"bar-defaults-current-barMaterial").visible);verify(!findChild(barPage,"bar-defaults-current-archLogoMode").visible);
  const picker=findChild(barPage,"bar-defaults-choice-barMaterial");verify(picker.visible);compare(picker.currentIndex,1);
  picker.activated(2);compare(barEdits.count,1);compare(barEdits.signalArguments[0][0].key,"barMaterial");compare(barEdits.signalArguments[0][1],"clear");
  const restore=findChild(barPage,"bar-defaults-restore-barMaterial");verify(restore.enabled);mouseClick(restore);
  compare(barEdits.count,2);compare(barEdits.signalArguments[1][1],"standard");
  const toggle=findChild(barPage,"bar-defaults-toggle-workspaceNameBold");verify(toggle.visible);verify(toggle.checked);
  verify(!findChild(barPage,"bar-defaults-restore-workspaceNameBold").enabled);
  mouseClick(toggle);compare(barEdits.count,3);compare(barEdits.signalArguments[2][1],false);
  verify(!findChild(barPage,"bar-defaults-choice-archLogoMode").visible);
  mouseClick(findChild(barPage,"bar-defaults-changed-only"));verify(barPage.changedOnly);waitForPolish(page);
  compare(barPage.visibleGroups.length,1);compare(barPage.visibleGroups[0].rows.length,1);compare(barPage.visibleGroups[0].id,"bar");
  mouseClick(findChild(page,"desktop-nav-personalization"));verify(!page.barActive);verify(!barPage.visible);
 }
 function test_light_dark_and_short_screen_render(){
  for(const mode of ["light","dark"]){Theme.mode=mode;waitForPolish(page);verify(grabImage(page).width===900);}
  test.width=640;test.height=480;tryCompare(page,"width",640);wait(20);waitForPolish(page);
  const current=findChild(page,"desktop-style-current"),bottom=findChild(page,"desktop-style-bottom");
  compare(current.x,bottom.x);verify(bottom.y>current.y);verify(current.width>0);
 }
}
''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_personalization.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__=='__main__':unittest.main()
