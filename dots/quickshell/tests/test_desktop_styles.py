"""Presentation profiles share colours and controls; verify geometry and persistence."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]
RUNNER=Path('/usr/lib/qt6/bin/qmltestrunner')

class DesktopStyleTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(),'Qt Quick Test unavailable')
    def test_profiles_preferences_and_edge_geometry(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);(root/'core').mkdir()
            for name in ['DesktopStyles.js','Appearance.qml','ControlLayout.js']:
                shutil.copyfile(ROOT/'core'/name,root/'core'/name)
            shutil.copyfile(ROOT/'services/LauncherGeometry.js',root/'core/LauncherGeometry.js')
            source=(ROOT/'core/AppearanceSettings.qml').read_text()
            setter=source[source.index('    readonly property string desktopStyle:'):source.index('    function setBarMaterial')]
            (root/'core/AppearanceSettings.qml').write_text('''pragma Singleton
import QtQuick
import "."
QtObject {
 property bool ready:true
 property var snapshot:({unknown:"preserve",clockShowYear:false})
 property string written:""
 property QtObject storage:QtObject{function setText(text){written=text}}
'''+setter+'}\n')
            (root/'core/ControlCenter.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property int finishes:0;function finishEditing(){finishes++}}')
            (root/'core/DesktopStyle.qml').write_text('''pragma Singleton
import QtQuick
import "DesktopStyles.js" as Styles
QtObject {
 readonly property var profile:Styles.profile(AppearanceSettings.desktopStyle,{})
 readonly property bool bottom:profile.bottom
 readonly property bool kali:AppearanceSettings.desktopStyle==="kali";property bool deepin:AppearanceSettings.desktopStyle==="deepin"
 readonly property bool skyline:AppearanceSettings.desktopStyle==="current"
}''')
            (root/'core/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool busy:false
 function run(args){AppearanceSettings.snapshot=Object.assign({},AppearanceSettings.snapshot,{desktopStyle:args[1]});AppearanceSettings.written=JSON.stringify(AppearanceSettings.snapshot)}
 property string mode:"dark"
 property color background:"#16171a"
 property color text:"white"
 property color surfaceAlt:"gray"
 property var colors:({onAccent:"#ffffff"})
 property color accent:"blue"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a)}
}''')
            (root/'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in ['AppearanceSettings','ControlCenter','DesktopStyle','Appearance','Theme']))
            (root/'tst_styles.qml').write_text('''import QtQuick
import QtTest
import "core"
import "core/DesktopStyles.js" as Styles
import "core/LauncherGeometry.js" as Geometry
import "core/ControlLayout.js" as Controls
TestCase {
 name:"DesktopProfiles"
 function test_switch_preserves_preferences_and_palette(){
  const accent=Theme.accent;
  for(const mode of ["light","dark"]){
   Theme.mode=mode;
   AppearanceSettings.setDesktopStyle("bottom");compare(Appearance.barHeight,44);compare(Appearance.panelRadius,8);compare(Theme.accent,accent);
   compare(AppearanceSettings.snapshot.unknown,"preserve");compare(AppearanceSettings.snapshot.clockShowYear,false);
   compare(JSON.parse(AppearanceSettings.written).desktopStyle,"bottom");
   AppearanceSettings.setDesktopStyle("deepin");compare(Appearance.barHeight,52);compare(Appearance.panelRadius,12);verify(DesktopStyle.bottom);verify(DesktopStyle.deepin);compare(Theme.accent,accent);
   compare(JSON.parse(AppearanceSettings.written).desktopStyle,"deepin");
   AppearanceSettings.setDesktopStyle("kali");compare(Appearance.barHeight,32);compare(Appearance.panelRadius,6);verify(DesktopStyle.kali);verify(!DesktopStyle.bottom);compare(Theme.accent,accent);
   AppearanceSettings.setDesktopStyle("i3");compare(Appearance.barHeight,24);compare(Appearance.panelRadius,0);verify(DesktopStyle.bottom);compare(JSON.parse(AppearanceSettings.written).desktopStyle,"i3");
   AppearanceSettings.setDesktopStyle("current");compare(Appearance.barHeight,24);compare(Appearance.panelRadius,20);
  }
  const before=AppearanceSettings.written;AppearanceSettings.setDesktopStyle("invalid");compare(AppearanceSettings.written,before);
  AppearanceSettings.ready=false;AppearanceSettings.setDesktopStyle("bottom");compare(AppearanceSettings.written,before);
 }
 function test_skyline_glass_is_thicker_in_the_light_theme(){
  // A pale tint at 0.70 settles on a mid grey over a dark backdrop; light glass must stay near-white there.
  AppearanceSettings.setDesktopStyle("current");
  Theme.mode="dark";
  fuzzyCompare(Appearance.panel.a,.65,.001);fuzzyCompare(Appearance.cascadePanel.a,.60,.001);fuzzyCompare(Appearance.notification.a,.62,.001);
  Theme.mode="light";
  fuzzyCompare(Appearance.panel.a,.88,.001);fuzzyCompare(Appearance.cascadePanel.a,.86,.001);fuzzyCompare(Appearance.notification.a,.86,.001);
  fuzzyCompare(Appearance.dock.a,.88,.001);
  // Over a dark backdrop (30 of 255) the panel still lands above 200, not on 178.
  const over=Appearance.panel.a*242+(1-Appearance.panel.a)*30;verify(over>200);
 }
 function test_bottom_controls_and_popups_on_small_and_scaled_monitors(){
  for(const height of [720,768,1080]){
   const y=Styles.barY(height,44,true);compare(y,height-44);
   compare(Controls.dropTarget({test:{bar:{x:1920,y:515+y-12,width:1366,height:56}}},2000,515+y+10),{place:"bar",output:"test"});
   const area=Geometry.bounds(1366,height,44,{enabled:false},true);
   verify(area.y+area.height<=y);compare(area.y,24);
   compare(Styles.popupY(44,240,true,6),-246);
  }
 }
 function test_deepin_details_keep_overview_height_and_screen_bounds(){
  for(const viewport of [768,1080]){
   const available=viewport-104,overview=636;
   const base=Styles.quickSettingsHeight(viewport,available,overview,false,true);
   compare(Styles.quickSettingsHeight(viewport,available,overview,true,true),base);
   verify(base<=available);verify(base<=overview);
   compare(Styles.quickSettingsHeight(viewport,available,overview,true,false),available);
  }
 }
 function test_custom_profiles_are_bounded(){
  const p=Styles.profile("bottom",{barHeight:900,controlHeight:400,panelOpacity:5,panelRadius:-3});
  compare(p.barHeight,64);compare(p.controlHeight,60);compare(p.panelOpacity,1);compare(p.panelRadius,0);
  compare(Styles.profile("current",{}).barHeight,24);
 }
}
''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_styles.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},text=True,capture_output=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__=='__main__':unittest.main()
