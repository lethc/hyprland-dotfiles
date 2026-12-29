"""Exercise the launcher's production Escape handler without desktop actions."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class LauncherEscapeTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_escape_closes_modes_and_dismisses_nested_views_first(self):
        source = (ROOT/'panels/AppLauncher.qml').read_text()
        handler = source[source.index('    function key(event) {'):source.index('    onMatchesChanged:')]
        with tempfile.TemporaryDirectory() as directory:
            fixture = Path(directory)/'tst_escape.qml'
            fixture.write_text('''import QtQuick
import QtTest
TestCase {
 name: "LauncherEscape"
 QtObject { id:appMenu;property bool visible:false }
 QtObject { id:query;property string text:"" }
 QtObject { id:emojiPane;function handleKey(event){return false} }
 QtObject {
  id:launcher
  property bool opened:true
  property bool previewOpen:false
  property bool preferencesOpen:false
  property bool choosingDefault:false
  property bool showPath:false
  property bool deepinCompact:false
  property bool translating:false
  property bool emojiMode:false
  property bool dictionaryMode:false
  property string savedWebQuery:"saved search"
  property string mode:"all"
  property string scopePath:""
  property string chosenEngine:""
  function setMode(value) { fail("Escape must not change search mode") }
  function closePreview() { previewOpen=false }
'''+handler+'''
 }
 function init() {
  launcher.opened=true;launcher.previewOpen=false;launcher.preferencesOpen=false;
  launcher.choosingDefault=false;appMenu.visible=false;
  launcher.scopePath="";launcher.chosenEngine="";
 }
 function sendEscape(){const event={key:Qt.Key_Escape,modifiers:Qt.NoModifier,accepted:false};launcher.key(event);verify(event.accepted);}
 function test_modes_close_directly(){
  for(const mode of ["all","clipboard","apps","files","actions","web","bookmarks","wallpaper"]){
   launcher.opened=true;launcher.mode=mode;sendEscape();verify(!launcher.opened);
   compare(launcher.mode,mode);
  }
 }
 function test_folder_and_engine_context_close(){
  launcher.scopePath="/tmp";launcher.chosenEngine="rd";sendEscape();verify(!launcher.opened);
 }
 function test_nested_views_dismiss_first(){
  appMenu.visible=true;launcher.previewOpen=true;launcher.preferencesOpen=true;launcher.choosingDefault=true;
  sendEscape();verify(!appMenu.visible);verify(launcher.opened);
  sendEscape();verify(!launcher.previewOpen);verify(launcher.opened);
  sendEscape();verify(!launcher.preferencesOpen);verify(launcher.opened);
  sendEscape();verify(!launcher.choosingDefault);compare(query.text,"saved search");verify(launcher.opened);
  sendEscape();verify(!launcher.opened);
 }
}
''')
            result = subprocess.run([str(RUNNER),'-input',str(fixture)],
                env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__ == '__main__':
    unittest.main()
