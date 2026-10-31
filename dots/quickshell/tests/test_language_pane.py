"""The terminal switch is bilingual, disabled while saving and restores failures."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class LanguagePaneTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_terminal_toggle_and_language_selection(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['core', 'widgets', 'panels']:
                (root / name).mkdir()
            shutil.copyfile(ROOT / 'panels/LanguagePane.qml', root / 'panels/LanguagePane.qml')
            for name in ['DesktopButton', 'DesktopSwitch', 'SurfaceEdge']:
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            definitions = {
                'Language': '''property var snapshot:({code:"es"});property bool busy:false;property string error:""
 property int calls:0;property bool fail:false
 readonly property string code:snapshot.code
 readonly property bool translateTerminal:snapshot.terminalMode!=="original"
 function tr(es,en){return code==="en_GB"?en:es;}
 function select(code){snapshot=Object.assign({},snapshot,{code});}
 function setTerminalTranslation(enabled){
  calls++;
  if(fail){error="Save failed";snapshot=Object.assign({},snapshot);return;}
  snapshot=Object.assign({},snapshot,{terminalMode:enabled?"interface":"original"});
 }''',
                'Theme': '''property string mode:"dark";property color text:"#eeeeee";property color muted:"#aaaaaa"
 property color background:"#16171a";property color accent:"#78abff";property color pressed:"#4788cc"
 property color accentHover:accent;property color red:"#ff6677";property color yellow:"#eebb55"
 function alpha(c,a){return Qt.rgba(c.r,c.g,c.b,a);}''',
                'Appearance': '''property color hairline:"#334455";property color control:"#25262a"
 property color pressed:"#456677";property color hover:"#34373e";property color selection:"#334877"
 property int controlRadius:9''',
            }
            for name, body in definitions.items():
                (root / f'core/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {' + body + '}')
            (root / 'core/qmldir').write_text('\n'.join(f'singleton {n} 1.0 {n}.qml' for n in definitions))
            (root / 'tst_language_pane.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "panels"
import "core"
TestCase {
 id:test;name:"TerminalLanguageOption";when:windowShown;width:360;height:760;visible:true
 LanguagePane{id:pane;anchors.fill:parent}
 function toggle(){return findChild(pane,"terminal-language-toggle");}
 function init(){Language.snapshot={code:"es"};Language.calls=0;Language.busy=false;Language.error="";Language.fail=false;pane.contentY=0;waitForPolish(pane);}
 function test_default_and_bilingual_toggle_preserve_desktop_language(){
  verify(toggle().checked);
  compare(toggle().Accessible.name,"Traducir la terminal");
  mouseClick(toggle(),15,11);compare(Language.calls,1);compare(Language.snapshot.terminalMode,"original");compare(Language.code,"es");
  Language.select("en_GB");compare(toggle().Accessible.name,"Translate terminal messages");verify(!toggle().checked);
  mouseClick(toggle(),15,11);compare(Language.snapshot.terminalMode,"interface");compare(Language.code,"en_GB");compare(Language.calls,2);
 }
 function test_busy_prevents_duplicate_requests(){
  Language.busy=true;verify(!toggle().enabled);mouseClick(toggle(),15,11);compare(Language.calls,0);
 }
 function test_failed_write_restores_the_checked_state(){
  Language.fail=true;mouseClick(toggle(),15,11);compare(Language.calls,1);verify(toggle().checked);verify(!!Language.error);
 }
 function test_small_panel_remains_scrollable_without_horizontal_overflow(){
  pane.anchors.fill=undefined;pane.width=280;pane.height=360;waitForPolish(pane);verify(pane.contentHeight>pane.height);
  verify(toggle().x+toggle().width<=pane.width);pane.anchors.fill=test;
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_language_pane.qml')], env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'}, text=True, capture_output=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('ReferenceError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
