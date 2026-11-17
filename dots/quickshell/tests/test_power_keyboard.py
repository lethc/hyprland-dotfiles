"""Exercise the power panel's real focus chain with commands captured by a stub."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')
class PowerKeyboardTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_tab_navigation_confirmation_and_escape(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for name in ['core','widgets','panels']:(root/name).mkdir()
            source=(ROOT/'panels/PowerMenu.qml').read_text()
            # Replace only the compositor window transport; retain the production UI and handlers.
            source=source.replace('import Quickshell\n','').replace('import Quickshell.Wayland\n','').replace('PanelWindow {','Item {',1)
            source='\n'.join(line for line in source.splitlines() if not any(line.strip().startswith(x) for x in ['screen:', 'color: "transparent"', 'exclusionMode:', 'WlrLayershell.']))
            source=source.replace('anchors { top: true; bottom: true; left: true; right: true }','anchors.fill: parent')
            source=source.replace('mask: Region {','property Item inputMask: Item {')
            (root/'panels/PowerMenu.qml').write_text(source)
            definitions={
                'Language':'property var commands:[]; function tr(es,en){return es;} function t(s){return s;} function execDetached(args){commands=commands.concat([args]);}',
                'Theme':'property color text:"white";property color muted:"grey";property color accent:"blue";',
                'Appearance':'property int panelRadius:20;property int controlRadius:9;property color selection:"blue";property color pressed:"grey";property color hover:"grey";property color control:"black";'
            }
            for name,body in definitions.items():(root/f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{'+body+'}')
            (root/'core/qmldir').write_text('\n'.join(f'singleton {n} 1.0 {n}.qml' for n in definitions))
            (root/'widgets/GlassSurface.qml').write_text('import QtQuick\nRectangle{}')
            (root/'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem{property real radius:0}')
            (root/'widgets/ChoiceChip.qml').write_text('import QtQuick.Controls\nButton{}')
            (root/'widgets/BarReveal.qml').write_text('import QtQuick\nItem{required property bool shown}')
            (root/'tst_power_keyboard.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "panels"
import "core"
TestCase {
 id:test;name:"PowerKeyboard";width:700;height:600;visible:true;when:windowShown
 PowerMenu {id:panel;barWindow:({})}
 function focused(){return panel.Window.window.activeFocusItem;}
 function init(){panel.shown=false;Language.commands=[];panel.shown=true;tryVerify(()=>focused() && focused().modelData && focused().modelData.option==="--logout");}
 function cleanup(){panel.shown=false;}
 function test_tab_and_backtab_wrap(){
  for(const name of ["--reboot","--shutdown"]){keyClick(Qt.Key_Tab);compare(focused().modelData.option,name);}
  keyClick(Qt.Key_Tab);verify(!focused().modelData);
  keyClick(Qt.Key_Tab);compare(focused().modelData.option,"--logout");
  keyClick(Qt.Key_Tab,Qt.ShiftModifier);verify(!focused().modelData);
  keyClick(Qt.Key_Backtab);compare(focused().modelData.option,"--shutdown");
  compare(Language.commands,[]);
 }
 function test_enter_space_confirmation(){
  keyClick(Qt.Key_Tab);keyClick(Qt.Key_Return);compare(panel.armed,"--reboot");compare(Language.commands,[]);
  keyClick(Qt.Key_Space);compare(Language.commands,[["systemctl","reboot"]]);verify(!panel.shown);
 }
 function test_focus_change_disarms_and_escape_cancels(){
  keyClick(Qt.Key_Return);compare(panel.armed,"--logout");keyClick(Qt.Key_Tab);compare(panel.armed,"");
  keyClick(Qt.Key_Return);compare(panel.armed,"--reboot");compare(Language.commands,[]);
  keyClick(Qt.Key_Escape);verify(!panel.shown);compare(Language.commands,[]);
 }
 function test_cancel_from_keyboard(){keyClick(Qt.Key_Backtab);keyClick(Qt.Key_Space);verify(!panel.shown);compare(Language.commands,[]);}
}
''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_power_keyboard.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen','QT_QUICK_BACKEND':'software'},text=True,capture_output=True,timeout=30)
            self.assertEqual(result.returncode,0,result.stdout+'\n'+result.stderr)
if __name__=='__main__':unittest.main()
