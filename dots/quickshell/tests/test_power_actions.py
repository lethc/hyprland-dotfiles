"""Test production power action confirmation without running system commands."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class PowerActionsTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_confirm_cancel_and_allowlisted_commands(self):
        source = (ROOT/'panels/PowerMenu.qml').read_text()
        action = source[source.index('    function run(option) {'):source.index('    screen:')]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'Language.qml').write_text('''pragma Singleton
import QtQuick
QtObject {property var commands:[];function execDetached(args){commands=commands.concat([args]);}}
''')
            (root/'qmldir').write_text('singleton Language 1.0 Language.qml\n')
            (root/'tst_power.qml').write_text('''import QtQuick
import QtTest
import "."
TestCase {
 name:"PowerActionConfirmation"
 QtObject {
  id:menu
  property string armed:""
  property bool visible:false
  onVisibleChanged: armed=""
'''+action+'''
 }
 function init(){menu.visible=false;menu.armed="";Language.commands=[];menu.visible=true;}
 function test_first_click_only_arms(){menu.run("--shutdown");compare(menu.armed,"--shutdown");compare(Language.commands,[]);verify(menu.visible);}
 function test_second_click_executes_expected_command_data(){
  for(const item of [["--logout",["hyprctl","eval","hl.dispatch(hl.dsp.exit())"]],["--reboot",["systemctl","reboot"]],["--shutdown",["systemctl","poweroff"]]]){
   menu.visible=true;Language.commands=[];menu.run(item[0]);menu.run(item[0]);
   compare(Language.commands,[item[1]]);verify(!menu.visible);compare(menu.armed,"");
  }
 }
 function test_changing_action_requires_confirmation_again(){menu.run("--shutdown");menu.run("--reboot");compare(Language.commands,[]);compare(menu.armed,"--reboot");}
 function test_closing_clears_confirmation(){menu.run("--shutdown");menu.visible=false;menu.visible=true;menu.run("--shutdown");compare(Language.commands,[]);}
 function test_unrecognized_action_never_executes(){menu.run("bad");menu.run("bad");compare(Language.commands,[]);compare(menu.armed,"");}
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root/'tst_power.qml')],
                env={**os.environ,'QT_QPA_PLATFORM':'offscreen'}, capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+'\n'+result.stderr)

if __name__ == '__main__':
    unittest.main()
