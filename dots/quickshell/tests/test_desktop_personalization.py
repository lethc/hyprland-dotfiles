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
            shutil.copyfile(ROOT/'panels/DesktopPersonalization.qml',root/'panels/DesktopPersonalization.qml')
            for name in ['DesktopStyleCard','DesktopButton']:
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
 property bool automatic:false;property string displayName:"Test palette"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a)}''',
                'Appearance':'''readonly property bool light:Theme.mode==="light"
 property int controlRadius:8
 readonly property color hover:Theme.alpha(Theme.text,.1)
 readonly property color control:Theme.alpha(Theme.text,.06)
 readonly property color pressed:Theme.alpha(Theme.text,.17)
 readonly property color hairline:Theme.alpha(Theme.text,.15)
 readonly property color divider:Theme.alpha(Theme.text,.1)''',
                'AppearanceSettings':'''property string desktopStyle:"current";property bool ready:true
 function setDesktopStyle(value){if(ready && ["current","bottom"].includes(value))desktopStyle=value}''',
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
TestCase {
 id:test;name:"Personalization";when:windowShown;visible:true;width:900;height:640
 Rectangle{anchors.fill:parent;color:Theme.background}
 DesktopPersonalization{id:page;anchors.fill:parent}
 SignalSpy{id:colors;target:page;signalName:"colorsRequested"}
 SignalSpy{id:controls;target:page;signalName:"controlsRequested"}
 SignalSpy{id:closed;target:page;signalName:"closeRequested"}
 function init(){test.width=900;test.height=640;Language.english=false;Theme.mode="dark";AppearanceSettings.ready=true;AppearanceSettings.desktopStyle="current";findChild(page,"personalization-search").clear();colors.clear();controls.clear();closed.clear();wait(20);waitForPolish(page);}
 function test_cards_switch_by_mouse_and_keyboard(){
  const current=findChild(page,"desktop-style-current"),bottom=findChild(page,"desktop-style-bottom");
  verify(current.selected);verify(!bottom.selected);verify(current.width>200);verify(bottom.x>current.x);
  mouseClick(bottom);compare(AppearanceSettings.desktopStyle,"bottom");verify(bottom.selected);
  current.forceActiveFocus();keyClick(Qt.Key_Space);compare(AppearanceSettings.desktopStyle,"current");
  AppearanceSettings.ready=false;mouseClick(bottom);compare(AppearanceSettings.desktopStyle,"current");
 }
 function test_search_filters_and_recovers(){
  const input=findChild(page,"personalization-search");
  input.text="inferior";tryCompare(page,"filteredStyles",[page.styles[1]]);
  input.text="no such theme";compare(page.filteredStyles.length,0);
  input.clear();compare(page.filteredStyles.length,2);
  Language.english=true;input.text="bottom";compare(page.filteredStyles.length,1);
 }
 function test_navigation_and_close(){
  mouseClick(findChild(page,"desktop-nav-colors"));compare(colors.count,1);
  mouseClick(findChild(page,"personalization-controls"));compare(controls.count,1);
  mouseClick(findChild(page,"desktop-settings-close"));compare(closed.count,1);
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
