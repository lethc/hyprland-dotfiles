"""The bar's workspace capsule: numerals, the applications of the others, and what each click does."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; property color background: "black"; property color muted: "gray"; function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) } function contrast(a, b) { return 1 }',
    'Appearance': 'property color hover: "gray"; property color pressed: "gray"; property color selection: "blue"; property int barControlHeight: 20; property int barControlSpacing: 8; property string uiFont: "sans"',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false',
    'Language': 'property var commands: []; function t(s) { return s } function tr(es, en) { return es } function execDetached(c) { commands = commands.concat([c.join(" ")]) }',
    'DockConfig': 'property string minimizedWorkspace: "special:minimized"',
    'AppearanceSettings': 'property string workspaceNameMode: "neutral"; property bool workspaceNameBold: true; property bool workspaceNameItalic: false; property bool workspaceNameOutline: false',
    'DesktopEntries': 'function heuristicLookup(id) { return id ? {name: "App " + id, icon: id} : null }',
    'Quickshell': 'function env(name) { return "/x" }',
    'Hyprland': 'property var spaces: []; property var windows: []; readonly property var workspaces: ({values: spaces}); readonly property var toplevels: ({values: windows})',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "bar"
import "core/WorkspaceApps.js" as Apps
TestCase {
 id: test; name: "WorkspaceCapsule"; when: windowShown; visible: true; width: 600; height: 40
 property var asked: []
 QtObject { id: barWindow; property string taskWorkspaceName: "3"; property int width: 1366; property var screen: ({name: "eDP-1"}); property var monitor: null }
 QtObject { id: desktop; function windowIcon(id) { return "icon:" + id } }
 WorkspaceGroup {
  id: group; barWindow: barWindow; desktop: desktop
  onWindowsRequested: test.asked.push("windows")
  onWorkspaceNameMenuRequested: item => test.asked.push("menu")
 }
 Item { width: 400; height: 24; Loader { id: capsule; sourceComponent: group.workspacesComponent } }
 function windows(map) {
  const list = [];
  for (const name in map) for (const id of map[name]) list.push({workspace: {name: name}, wayland: {appId: id}});
  Hyprland.windows = list;
 }
 function init() {
  const here = {name: "eDP-1"}, away = {name: "HDMI-A-1"};
  Hyprland.spaces = [{name: "10", monitor: here}, {name: "4", monitor: here}, {name: "3", monitor: here}, {name: "1", monitor: away}, {name: "special:notes", monitor: here}];
  windows({"3": ["claude"], "4": ["foot", "foot", "chrome"], "10": ["a", "b", "c", "d", "e"]});
  barWindow.taskWorkspaceName = "3"; barWindow.width = 1366; asked = []; Language.commands = [];
  waitForPolish(test); wait(30);
 }
 function segments() { return capsule.item.children[0].children.filter(c => c.modelData !== undefined) }
 function test_segments_are_this_screens_in_order() {
  compare(segments().map(s => s.modelData), ["3", "4", "10"]);
  compare(segments().map(s => group.labelFor(s.modelData)), ["III", "IV", "X"]);
  compare(segments().map(s => s.selected), [true, false, false]);
 }
 function test_only_the_others_show_their_applications() {
  const s = segments();
  compare(s[0].apps, {shown: [], more: 0}); compare(s[1].apps, {shown: ["foot", "chrome"], more: 0});
  compare(s[2].apps, {shown: ["a", "b"], more: 3}); compare(s[1].tooltipText, "Espacio IV · App foot · App chrome");
  barWindow.width = 1920; compare(segments()[2].apps, {shown: ["a", "b", "c"], more: 2});
  compare(Apps.summary(["a", "", "b", undefined, "c"], 2), {shown: ["a", "b", "c"], more: 0});
 }
 function test_clicks() {
  const s = segments();
  mouseClick(s[0], 5, 5); compare(asked, ["windows"]); compare(Language.commands.length, 0);
  mouseClick(s[0], 5, 5, Qt.RightButton); compare(asked, ["windows", "menu"]);
  mouseClick(s[1], 5, 5); compare(asked.length, 2); verify(Language.commands[0].includes("workspace = 4"));
 }
 function test_the_pill_follows_the_workspace_and_a_special_one_has_none() {
  barWindow.taskWorkspaceName = "4"; compare(segments().map(s => s.selected), [false, true, false]);
  barWindow.taskWorkspaceName = "special:notes"; compare(segments().map(s => s.selected), [false, false, false]);
 }
}
'''


class WorkspaceCapsuleTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_capsule(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'bar'):
                (root / folder).mkdir()
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            shutil.copyfile(ROOT / 'core/WorkspaceApps.js', root / 'core/WorkspaceApps.js')
            shutil.copyfile(ROOT / 'widgets/BarTile.qml', root / 'widgets/BarTile.qml')
            for name, body in {'AppIcon': 'property string iconSource; property size sourceSize',
                               'SurfaceEdge': 'property real radius; property real strength', 'ArchLogo': '',
                               'BarTooltip': 'property var target; property string text; property bool hovered',
                               'BusyCursor': 'property bool busy'}.items():
                (root / f'widgets/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            for name in ('WorkspaceGroup', 'SpecialWorkspaceTile'):
                source = (ROOT / f'modules/bar/{name}.qml').read_text()
                source = source.replace('import Quickshell.Hyprland\n', '').replace('import Quickshell\n', '').replace('"../../', '"../')
                (root / f'bar/{name}.qml').write_text(source)
            (root / 'bar/Scope.qml').write_text('import QtQuick\nItem {}\n')
            (root / 'tst_capsule.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_capsule.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
