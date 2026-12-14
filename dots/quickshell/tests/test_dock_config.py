"""Exercise the real dock preference model with FileView I/O isolated."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class DockConfigTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_defaults_and_private_overrides(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = (ROOT/'core/DockConfig.qml').read_text()
            source = '\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell'))
            source = source.replace('Scope {', 'Item {', 1).replace('FileViewError.FileNotFound', '2')
            for name in ['settings', 'defaultsFile']:
                source = source.replace('id: '+name, 'id: '+name+'\n        objectName: "'+name+'"')
            (root/'DockConfig.qml').write_text(source)
            (root/'Paths.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property string dockDefaults:"defaults";property string dockConfig:"personal"}')
            (root/'Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {function t(s){return s;}function tr(es,en){return es;}}')
            (root/'qmldir').write_text('singleton DockConfig 1.0 DockConfig.qml\nsingleton Paths 1.0 Paths.qml\nsingleton Language 1.0 Language.qml\n')
            (root/'FileView.qml').write_text('''import QtQuick
QtObject {
 property string path;property bool blockLoading;property bool atomicWrites;property bool printErrors;property bool watchChanges
 property bool initialized:false;property bool missing:path==="personal"
 property string payload:path==="defaults"?'{"iconSize":48,"magnificationEnabled":true,"position":"bottom"}':""
 property int writes:0;property string written:""
 signal loaded;signal loadFailed(var failure);signal fileChanged;signal saveFailed
 function text(){if(!initialized){initialized=true;Qt.callLater(reload);}return payload;}
 function reload(){if(missing)loadFailed(2);else loaded();}
 function setText(value){writes++;written=value;payload=value;missing=false;}
}''')
            (root/'tst_config.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "."
TestCase {
 name:"DockPersonalPreferences";when:windowShown
 property var defaultsFile
 property var personal
 function initTestCase(){
  defaultsFile=findChild(DockConfig,"defaultsFile");personal=findChild(DockConfig,"settings");
  tryCompare(DockConfig,"ready",true);
 }
 function init(){
  defaultsFile.missing=false;defaultsFile.payload='{"iconSize":48,"magnificationEnabled":true,"position":"bottom","magnification":1.6}';defaultsFile.reload();
  personal.missing=true;personal.payload="";personal.reload();
  defaultsFile.writes=0;personal.writes=0;
 }
 function test_first_run_uses_defaults_without_writing_any_file(){
  compare(DockConfig.iconSize,48);compare(DockConfig.magnificationEnabled,true);
  compare(defaultsFile.writes,0);compare(personal.writes,0);
  compare(defaultsFile.path,"defaults");compare(personal.path,"personal");verify(personal.atomicWrites);
 }
 function test_ui_changes_only_write_overrides_and_keep_default_file_untouched(){
  const bundled=defaultsFile.payload;
  DockConfig.setMagnificationEnabled(false);
  compare(DockConfig.magnificationEnabled,false);compare(DockConfig.iconSize,48);
  compare(JSON.parse(personal.written),{magnificationEnabled:false});
  compare(defaultsFile.payload,bundled);compare(defaultsFile.writes,0);
  personal.reload();compare(DockConfig.magnificationEnabled,false);
 }
 function test_unknown_preferences_and_custom_zoom_survive_updates(){
  personal.missing=false;personal.payload='{"magnification":1.7,"custom":"keep","position":"left"}';personal.reload();
  DockConfig.setAutoHide(false);DockConfig.setMagnificationEnabled(true);
  const saved=JSON.parse(personal.written);
  compare(saved.custom,"keep");compare(saved.position,"left");compare(saved.magnification,1.7);
  compare(saved.autoHide,false);compare(DockConfig.magnification,1.7);compare(defaultsFile.writes,0);
 }
 function test_stack_choices_are_validated_and_saved_as_overrides(){
  compare(DockConfig.stackFolder,"downloads");compare(DockConfig.stackSort,"added");
  compare(DockConfig.stackDisplay,"stack");compare(DockConfig.stackView,"fan");
  DockConfig.setStack("folder","pictures");DockConfig.setStack("view","grid");
  compare(DockConfig.stackFolder,"pictures");compare(DockConfig.stackView,"grid");
  compare(JSON.parse(personal.written),{stackFolder:"pictures",stackView:"grid"});
  personal.payload='{"stackFolder":"/etc","stackSort":"size","stackView":7}';personal.reload();
  compare(DockConfig.stackFolder,"downloads");compare(DockConfig.stackSort,"added");compare(DockConfig.stackView,"fan");
 }
 function test_new_defaults_apply_to_options_without_an_override(){
  DockConfig.setPosition("left");
  defaultsFile.payload='{"iconSize":56,"position":"right"}';defaultsFile.reload();
  compare(DockConfig.iconSize,56);compare(DockConfig.position,"left");compare(defaultsFile.writes,0);
 }
 function test_invalid_private_file_is_preserved_and_blocks_saves(){
  DockConfig.setPosition("right");const good=personal.payload;
  personal.payload="broken";personal.reload();verify(!DockConfig.ready);verify(DockConfig.error.length>0);
  const writes=personal.writes;DockConfig.setAutoHide(false);compare(personal.writes,writes);
  compare(personal.payload,"broken");compare(DockConfig.position,"right");
  personal.payload=good;personal.reload();verify(DockConfig.ready);compare(DockConfig.error,"");
 }
 function test_invalid_defaults_do_not_allow_overwriting_personal_settings(){
  defaultsFile.payload="[]";defaultsFile.reload();verify(!DockConfig.ready);
  DockConfig.setPosition("left");compare(personal.writes,0);compare(defaultsFile.writes,0);
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root/'tst_config.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM':'offscreen'},
                                    capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout+'\n'+result.stderr)

if __name__ == '__main__':
    unittest.main()
