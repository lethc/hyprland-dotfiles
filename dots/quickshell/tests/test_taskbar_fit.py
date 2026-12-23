"""The bar's application list goes from names to icons as its room shrinks, and survives closing windows."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }',
    'Appearance': 'property color hover: "gray"; property color pressed: "gray"; property color selection: "blue"; property int barControlHeight: 20; property string uiFont: "sans"',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false',
    'Language': 'function t(s) { return s }',
    'DockConfig': 'property string minimizedWorkspace: "special:minimized"',
    'DesktopEntries': 'function heuristicLookup(id) { return id ? {name: "App " + id, icon: id} : null }',
    'Hyprland': 'property var list: []; readonly property var toplevels: ({values: list})',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "bar"
TestCase {
 id: test; name: "Taskbar"; when: windowShown; visible: true; width: 900; height: 40
 QtObject { id: barWindow; property string taskWorkspaceName: "1"; property Item contentItem: test }
 QtObject { id: desktop; function windowIcon(id) { return id } }
 Component { id: wayland; QtObject { property string appId; property string title: ""; property bool activated: false; function activate() {} } }
 Taskbar { id: bar; barWindow: barWindow; desktop: desktop; availableWidth: 800 }
 function make(count, active) {
  const made = [];
  for (let i = 0; i < count; ++i) made.push(wayland.createObject(null, {appId: "w" + i, activated: i === active}));
  Hyprland.list = made.map(w => ({workspace: {name: "1"}, wayland: w}));
  return made;
 }
 function test_steps() {
  make(5, 2); bar.availableWidth = 800;
  compare(bar.fit.mode, "names"); compare(bar.namedIndex, 2); compare(bar.width, bar.fit.width);
  bar.availableWidth = 230; compare(bar.fit.mode, "active");
  bar.availableWidth = 150; compare(bar.fit.mode, "icons"); compare(bar.width, 138);
 }
 function test_the_name_stays_while_the_focus_is_elsewhere() {
  const made = make(5, 2); bar.availableWidth = 230; compare(bar.namedIndex, 2);
  made[2].activated = false; compare(bar.namedIndex, 2); compare(bar.fit.mode, "active");
 }
 // A window opens and closes before the bar has drawn it: its delegate is only created on the
 // next polish, when Hyprland's list still counts the window. This crashed Quickshell at startup.
 function test_a_window_closes_before_it_is_drawn() {
  for (let n = 0; n < 20; ++n) {
   Hyprland.list = []; wait(0);
   const made = make(2, 0);
   made[1].destroy(); made.length = 0; wait(20);
   compare(bar.fit.widths.length, 2);
  }
  Hyprland.list = [];
 }
 // A window dies before Hyprland's list says so, and the room changes in between.
 function test_room_changes_while_windows_close() {
  for (let n = 0; n < 60; ++n) {
   const made = make(8, 3); wait(0);
   made[3].destroy(); made[5].destroy(); made.length = 0; wait(1); gc();
   bar.availableWidth = 150 + n * 10; compare(bar.fit.widths.length, 8);
  }
  Hyprland.list = []; compare(bar.fit.width, 0); verify(!bar.visible);
 }
}
'''


@unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
class TaskbarFitTests(unittest.TestCase):
    def run_qml(self, path):
        result = subprocess.run([str(RUNNER), '-input', str(path)], text=True, capture_output=True, timeout=60,
                                env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn('TypeError', result.stdout + result.stderr)

    def test_fit(self):
        self.run_qml(ROOT / 'tests/qml/tst_taskbar_fit.qml')

    def test_taskbar_with_closing_windows(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'bar'):
                (root / folder).mkdir()
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            shutil.copyfile(ROOT / 'core/TaskbarFit.js', root / 'core/TaskbarFit.js')
            for name, body in {'AppIcon': 'property string iconSource; property size sourceSize',
                               'SurfaceEdge': 'property real radius; property real strength',
                               'BarTooltip': 'property var target; property string text; property bool hovered'}.items():
                (root / f'widgets/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            taskbar = (ROOT / 'modules/bar/Taskbar.qml').read_text()
            taskbar = taskbar.replace('import Quickshell.Hyprland\n', '').replace('import Quickshell\n', '').replace('"../../', '"../')
            (root / 'bar/Taskbar.qml').write_text(taskbar)
            (root / 'tst_taskbar.qml').write_text(TEST)
            self.run_qml(root / 'tst_taskbar.qml')


if __name__ == '__main__':
    unittest.main()
