"""Run the real dock model with launcher and native I/O boundaries stubbed."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')


class DockLaunchOriginTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_only_dock_launches_request_icon_feedback(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root/'core').mkdir()
            (root/'services').mkdir()
            source = (ROOT/'services/DockState.qml').read_text()
            source = '\n'.join(line for line in source.splitlines() if not line.startswith('import Quickshell'))
            source = source.replace('Scope {', 'Item {', 1).replace('FileViewError.FileNotFound', '2')
            (root/'services/DockState.qml').write_text(source)
            for name in ('DockActions.js', 'DockFocus.js', 'NativeMinimize.js', 'DockAnimation.js'):
                shutil.copyfile(ROOT/'services'/name, root/'services'/name)
            (root/'services/FileView.qml').write_text('''import QtQuick
QtObject {
 property bool atomicWrites;property bool blockLoading;property bool blockWrites;property bool printErrors;property string path
 signal loaded;signal loadFailed(var failure);signal saveFailed
 function text(){return "";}function setText(value){}
}''')
            (root/'services/Process.qml').write_text('''import QtQuick
QtObject {
 property var command;property bool stdinEnabled;property bool running:false;property QtObject stdout
 signal started;signal exited(int code,int status)
 function write(text){}
}''')
            (root/'services/StdioCollector.qml').write_text('import QtQuick\nQtObject {property string text;signal streamFinished}')
            (root/'services/IpcHandler.qml').write_text('import QtQuick\nQtObject {property string target}')
            definitions = {
                'Hyprland': '''property var toplevels:({values:[]});property var activeToplevel:null;property var focusedMonitor:({name:"HDMI-A-1"})
 signal rawEvent(var event)
 function refreshToplevels(){}function refreshWorkspaces(){}function refreshMonitors(){}''',
                'DesktopEntries': 'function heuristicLookup(id){return null;}',
                'Paths': 'property string dockState:"unused";function script(name){return name;}',
                'Language': 'function t(s){return s;}',
                'DockConfig': 'property string minimizedWorkspace:"special:quickshell-dock";property int recentLimit:5'
            }
            for name, body in definitions.items():
                (root/'core'/f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {'+body+'}')
            (root/'core/qmldir').write_text('\n'.join(f'singleton {name} 1.0 {name}.qml' for name in definitions))
            (root/'tst_origin.qml').write_text('''pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "core"
import "services"
TestCase {
 id:test;name:"DockLaunchOrigin";when:windowShown
 property var app:({id:"test-app",name:"Test",command:["mock-app"]})
 QtObject {
  id:launcher
  property var apps:[test.app];property var pins:[];property bool ready:true;property string error:""
  property int launches:0
  signal applicationLaunched(string appId)
  property var command
  function launch(app,command){launches++;launcher.command=command;if(app.command?.length)applicationLaunched(app.id);}
 }
 DockState{id:dock;launcher:launcher}
 SignalSpy{id:feedback;target:dock;signalName:"applicationLaunched"}
 function init(){feedback.clear();dock.ready=true;dock.recents=[];launcher.launches=0;}
 function test_launcher_updates_recents_without_bouncing(){
  launcher.launch(app);
  compare(launcher.launches,1);compare(feedback.count,0);verify(dock.recents.includes(app.id));
 }
 function test_dock_launch_bounces_once_even_though_launcher_emits_its_signal(){
  dock.launch(app.id);
  compare(launcher.launches,1);compare(feedback.count,1);
  compare(feedback.signalArguments[0][0],app.id);compare(feedback.signalArguments[0][1],"HDMI-A-1");
 }
 function test_clicking_a_closed_app_uses_the_dock_launch_path(){
  dock.activateApp(app.id,false,{output:"HDMI-A-1"});
  compare(launcher.launches,1);compare(feedback.count,1);
 }
 function test_new_window_action_still_bounces(){
  dock.activateApp(app.id,true,null);
  compare(launcher.launches,1);compare(feedback.count,1);
 }
 function test_an_action_of_the_application_runs_its_own_command(){
  app.actions=[{id:"new-private-window",name:"Private",command:["mock-app","--private-window"]}];
  dock.launch(app.id,"new-private-window");compare(launcher.launches,1);compare(launcher.command,["mock-app","--private-window"]);compare(feedback.count,1);
  dock.launch(app.id,"missing");compare(launcher.launches,1);
  dock.launch(app.id);compare(launcher.command,undefined);
 }
 function test_unknown_app_never_bounces(){dock.launch("missing");compare(launcher.launches,0);compare(feedback.count,0);}
}
''')
            result = subprocess.run([str(RUNNER), '-input', str(root/'tst_origin.qml')],
                                    cwd=root, env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    text=True, capture_output=True, timeout=20)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
