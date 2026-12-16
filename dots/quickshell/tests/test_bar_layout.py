"""Exercise the saved output orders with the production QML preference store."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class BarLayoutTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_output_orders_persist_and_invalid_files_are_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            core = root/'core'
            core.mkdir()
            shutil.copyfile(ROOT/'core/BarOrder.js',core/'BarOrder.js')
            source=(ROOT/'core/BarLayout.qml').read_text()
            source='\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell'))
            source=source.replace('Scope {','Item {',1).replace('FileViewError.FileNotFound','2').replace('id: storage','id: storage\n        objectName:"storage"')
            (core/'BarLayout.qml').write_text(source)
            (core/'Paths.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property string barLayoutState:"unused"}')
            (core/'Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{function t(s){return s;}}')
            (core/'qmldir').write_text('singleton BarLayout 1.0 BarLayout.qml\nsingleton Paths 1.0 Paths.qml\nsingleton Language 1.0 Language.qml\n')
            (core/'FileView.qml').write_text('''import QtQuick
QtObject {
 property string path;property bool blockLoading;property bool watchChanges;property bool atomicWrites;property bool printErrors
 property string written:"";property int writes:0
 signal fileChanged;signal loaded;signal loadFailed(var failure);signal saveFailed
 function text(){if(!written)Qt.callLater(()=>loadFailed(2));return written;}
 function setText(s){written=s;writes++;}
 function reload(){loaded();}
}''')
            (root/'tst_bar.qml').write_text('''import QtQuick
import QtTest
import "core"
TestCase {
 name:"BarLayoutPersistence";when:windowShown
 function test_profiles_and_validation(){
  const file=findChild(BarLayout,"storage");tryCompare(BarLayout,"ready",true);
  const saved={version:1,order:["clock","volume"],leftOrder:["b","a"],unknown:"keep",monitorOrders:{"HDMI-A-1":{leftOrder:["a","b"],custom:42}}};
  file.written=JSON.stringify(saved);file.reload();
  const writes=file.writes;
  BarLayout.move("a","b",["a","b"],"left","eDP-1");compare(file.writes,writes);
  BarLayout.setUnlocked(true);BarLayout.move("a","b",["a","b"],"left","eDP-1");
  compare(BarLayout.arrange(["a","b"],"left","eDP-1"),["a","b"]);
  compare(BarLayout.arrange(["a","b"],"left","offline"),["b","a"]);
  compare(BarLayout.snapshot.monitorOrders["HDMI-A-1"].custom,42);compare(BarLayout.snapshot.unknown,"keep");
  const good=file.written;file.reload();verify(BarLayout.ready);verify(BarLayout.unlocked);
  compare(BarLayout.arrange(["a","b"],"left","eDP-1"),["a","b"]);
  BarLayout.publishPreview("eDP-1","left",[{key:"a"}]);compare(file.written,good);
  BarLayout.removePreview("eDP-1");compare(file.written,good);
  BarLayout.resetMonitor("eDP-1");compare(BarLayout.arrange(["a","b"],"left","eDP-1"),["b","a"]);
  verify(!!BarLayout.snapshot.monitorOrders["HDMI-A-1"]);
  const invalid=JSON.stringify({monitorOrders:{"eDP-1":{leftOrder:["a","a"]}}});
  file.written=invalid;file.reload();verify(!BarLayout.ready);
  BarLayout.setUnlocked(true);BarLayout.move("a","b",["a","b"],"left","eDP-1");compare(file.written,invalid);
  file.written=good;file.reload();verify(BarLayout.ready);
  // The i3 bar's list is separate from the top bar's, per monitor or global.
  BarLayout.move("i3:b","i3:a",["i3:a","i3:b"],"i3","eDP-1");
  compare(BarLayout.arrange(["i3:a","i3:b"],"i3","eDP-1"),["i3:b","i3:a"]);
  compare(BarLayout.arrange(["i3:a","i3:b"],"i3","offline"),["i3:a","i3:b"]);
  compare(BarLayout.arrange(["a","b"],"left","eDP-1"),["a","b"]);
  compare(BarLayout.snapshot.order,["clock","volume"]);
  BarLayout.move("i3:a","",["i3:a","i3:b"],"i3");
  compare(BarLayout.snapshot.i3Order,["i3:b","i3:a"]);
  BarLayout.resetOrder();
  compare(BarLayout.snapshot.i3Order,[]);compare(BarLayout.snapshot.order,[]);compare(BarLayout.snapshot.leftOrder,[]);
 }
}''')
            result=subprocess.run([str(RUNNER),'-input',str(root/'tst_bar.qml')],env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=20)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)

if __name__=='__main__':unittest.main()
