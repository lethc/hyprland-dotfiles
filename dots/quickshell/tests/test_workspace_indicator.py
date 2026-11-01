"""The bar follows live workspace changes without waiting for monitor snapshots."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

class WorkspaceIndicatorTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_live_selection_special_workspaces_and_monitor_isolation(self):
        source = (ROOT/'modules/bar/BarWindow.qml').read_text()
        binding = source[source.index('    readonly property string taskWorkspaceName:'):source.index('    required property var vpn')]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'core').mkdir()
            (root/'core/qmldir').write_text('singleton DockConfig 1.0 DockConfig.qml\n')
            (root/'core/DockConfig.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property string minimizedWorkspace:"special:quickshell-dock"}')
            (root/'Bar.qml').write_text('import QtQuick\nimport "core"\nQtObject {property var monitor\n'+binding+'}')
            (root/'tst_indicator.qml').write_text('''import QtQuick
import QtTest
TestCase {
 name:"WorkspaceIndicator"
 QtObject {id:first;property var activeWorkspace:({name:"2"});property var lastIpcObject:({activeWorkspace:{name:"1"},specialWorkspace:{name:""}})}
 QtObject {id:second;property var activeWorkspace:({name:"Extra"});property var lastIpcObject:({activeWorkspace:{name:"Extra"},specialWorkspace:{name:""}})}
 Bar {id:bar;monitor:first}
 Bar {id:other;monitor:second}
 function test_updates_before_snapshot_and_keeps_monitors_independent(){
  compare(bar.taskWorkspaceName,"2");compare(other.taskWorkspaceName,"Extra");
  first.activeWorkspace={name:"3"};compare(bar.taskWorkspaceName,"3");compare(other.taskWorkspaceName,"Extra");
  second.activeWorkspace={name:"Notas"};compare(other.taskWorkspaceName,"Notas");compare(bar.taskWorkspaceName,"3");
  first.lastIpcObject={activeWorkspace:{name:"2"},specialWorkspace:{name:"special:notes"}};
  compare(bar.taskWorkspaceName,"special:notes");
  first.lastIpcObject={activeWorkspace:{name:"2"},specialWorkspace:{name:"special:quickshell-dock"}};
  compare(bar.taskWorkspaceName,"3");
  first.activeWorkspace=null;compare(bar.taskWorkspaceName,"2");
 }
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root/'tst_indicator.qml')], env={**os.environ,'QT_QPA_PLATFORM':'offscreen'},capture_output=True,text=True,timeout=15)
            self.assertEqual(result.returncode,0,result.stdout+result.stderr)
