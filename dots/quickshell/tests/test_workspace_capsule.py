"""The bar's workspaces: numerals, applications, special workspaces, layout and what each click does."""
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
    'Appearance': 'property color hover: "gray"; property color pressed: "gray"; property string barLook: ""; readonly property bool barIslands: ["islands", "mix"].includes(barLook); property color barGlass: "gray"; property color barRim: "gray"; property color barActive: "blue"; property color barActiveRim: "blue"; property color selection: "blue"; property int barControlHeight: 20; property int barControlSpacing: 8; property string uiFont: "sans"',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false; property bool skyline: false',
    'Language': 'property var commands: []; function t(s) { return s } function tr(es, en) { return es } function execDetached(c) { commands = commands.concat([c.join(" ")]) }',
    'BarLayout': 'property bool unlocked: false',
    'DockConfig': 'property string minimizedWorkspace: "special:minimized"',
    'AppearanceSettings': 'property string workspaceNameMode: "neutral"; property bool workspaceNameBold: true; property bool workspaceNameItalic: false; property bool workspaceNameOutline: false; property bool workspaceNameShown: false',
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
 property var hovers: []
 QtObject { id: barWindow; property string taskWorkspaceName: "3"; property int width: 1366; property var screen: ({name: "eDP-1"}); property var monitor: null }
 QtObject { id: desktop; function windowIcon(id) { return "icon:" + id } }
 WorkspaceGroup {
  id: group; barWindow: barWindow; desktop: desktop
  layoutState: ({selected: {icon: "filter_none", name: "Flotante", shortName: "Libre"}, layoutOf: name => ({name: name === "4" ? "Dwindle" : "Libre"})})
  onLayoutMenuToggled: item => test.asked.push("layout of " + (item.workspace ?? "the piece"))
  onLayoutMenuRequested: item => test.asked.push("layout")
  onLayoutHoverChanged: inside => test.hovers.push(inside)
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
  barWindow.taskWorkspaceName = "3"; barWindow.width = 1366; asked = []; hovers = []; Language.commands = [];
  mouseMove(test, 590, 35);
  waitForPolish(test); wait(30);
 }
 function segments() { return capsule.item.children[0].children.filter(c => c.modelData !== undefined) }
 function test_segments_are_this_screens_in_order() {
  compare(segments().map(s => s.modelData), ["3", "4", "10"]);
  compare(segments().map(s => group.labelFor(s.modelData)), ["III", "IV", "X"]);
  compare(segments().map(s => s.selected), [true, false, false]);
 }
 function layoutOf(s) { return s.children.find(c => c.layoutState !== undefined) }
 function test_special_workspaces_close_the_capsule() {
  windows({"3": ["claude"], "special:notes": ["zen"], "special:todos": ["tick"], "special:zeta": ["x"], "special:minimized": ["y"], "special:notes-pair-inactive": ["z"]});
  compare(segments().map(s => s.modelData), ["3", "4", "10", "special:todos", "special:notes", "special:zeta"]);
  waitForPolish(test); wait(30);
  const notes = segments()[4]; compare(notes.tooltipText, "Notas"); compare(notes.apps.shown, []);
  mouseClick(notes, 5, 5); verify(Language.commands[0].includes('toggle_special("notes")')); compare(asked, []);
  mouseClick(notes, 5, 5, Qt.RightButton); compare(asked, []);
  barWindow.taskWorkspaceName = "special:empty"; compare(segments().map(s => s.modelData).slice(-2), ["special:empty", "special:zeta"]);
 }
 function test_the_layout_goes_with_the_current_workspace() {
  windows({"special:notes": ["zen"]}); waitForPolish(test); wait(30);
  compare(segments().map(s => layoutOf(s).visible), [true, false, false, false]);
  const three = segments()[0], layout = layoutOf(three);
  compare(layout.x + layout.width, three.width); verify(layout.x >= 22);
  mouseClick(layout, 2, 5); compare(asked, ["layout"]);
  mouseClick(three, layout.x - 2, 5); compare(asked, ["layout", "windows"]);
  mouseMove(layout, 12, 8); tryVerify(() => asked.length === 3); compare(asked[2], "layout"); compare(hovers.slice(-1), [true]);
  barWindow.taskWorkspaceName = "special:notes"; tryVerify(() => hovers.slice(-1)[0] === false);
  compare(segments().map(s => layoutOf(s).visible), [false, false, false, true]);
 }
 // Skyline: the plan of each workspace instead of its numeral and icons.
 function plans(list) {
  barWindow.monitor = {lastIpcObject: {x: 1920, y: 515, width: 1366, height: 768, scale: 1, transform: 0, reserved: [0, 24, 0, 0]}};
  Hyprland.windows = list.map(w => ({workspace: {name: w[0]}, wayland: {appId: w[1], activated: !!w[4]},
   lastIpcObject: {address: w[1], at: w[2], size: w[3], floating: false, fullscreen: 0, focusHistoryID: w[4] ? 0 : 1}}));
  DesktopStyle.skyline = true; Appearance.barLook = "glass"; waitForPolish(test); wait(250);
 }
 function cleanup() { DesktopStyle.skyline = false; Appearance.barLook = ""; barWindow.monitor = null; AppearanceSettings.workspaceNameShown = false; BarLayout.unlocked = false }
 function maps() { return capsule.item.children.filter(c => c.modelData !== undefined) }
 readonly property var three: [["3", "0xa", [1920, 539], [820, 744], true], ["3", "0xb", [2740, 539], [546, 744]], ["4", "0xc", [1920, 539], [1366, 744]], ["special:notes", "0xd", [0, 0], [10, 10]]]
 function test_a_workspace_is_the_plan_of_its_windows() {
  plans(three); const m = maps();
  compare(m.map(s => s.modelData), ["3", "4", "10", "special:notes"]);
  compare(m.map(s => s.width), [38, 38, 38, 18]); compare(m.map(s => s.pieces.length), [2, 1, 0, 0]);
  compare(m[0].pieces.map(p => [p.x, p.width, p.active]), [[0, 17, true], [18, 12, false]]);
  compare(m.map(s => s.lit), [true, false, false, false]);
  compare(m[1].tooltipText, "Espacio IV · Dwindle · App 0xc"); compare(m[0].tooltipText, "Espacio III · Libre · App 0xa · App 0xb"); compare(m[3].tooltipText, "Notas · Libre");
 }
 function test_a_click_on_the_plan_goes_to_that_window() {
  plans(three); const m = maps();
  mouseClick(m[0], 25, 10); verify(Language.commands[0].includes('address:0xb')); verify(!Language.commands[0].includes("workspace =")); compare(asked, []);
  mouseClick(m[0], 8, 10); compare(asked, ["windows"]);
  mouseClick(m[1], 8, 10); verify(Language.commands[1].includes("workspace = 4") && Language.commands[1].includes("address:0xc"));
  mouseClick(m[2], 8, 10); verify(Language.commands[2].includes("workspace = 10")); verify(!Language.commands[2].includes("address:"));
  mouseClick(m[3], 8, 10); verify(Language.commands[3].includes('toggle_special("notes")'));
  // A right click on another one goes there, and the menu of its layout opens on arrival.
  mouseClick(m[1], 8, 10, Qt.RightButton); verify(Language.commands[4].includes("workspace = 4") && !Language.commands[4].includes("address:")); compare(asked, ["windows"]);
  mouseClick(m[3], 8, 10, Qt.RightButton); compare(asked.length, 1);
  // Even if the one it left was empty and is gone, with all the plans made again.
  Hyprland.spaces = Hyprland.spaces.filter(w => w.name !== "10"); barWindow.taskWorkspaceName = "4"; tryVerify(() => asked.length === 2); compare(asked[1], "layout of 4"); compare(group.layoutWanted, "");
  // One that never arrives is forgotten.
  mouseClick(maps()[0], 8, 10, Qt.RightButton); compare(group.layoutWanted, "3"); tryCompare(group, "layoutWanted", "", 2500); barWindow.taskWorkspaceName = "3"; wait(300); compare(asked.length, 2);
 }
 // Resting the pointer opens nothing: the menu of the layout is for a click.
 function test_the_layout_has_its_own_piece() {
  plans(three); const m = maps(), p = capsule.item.children.find(c => c.layout !== undefined);
  compare(p.label, "Libre"); compare(p.icon, "filter_none"); compare(p.width, Math.round(p.width)); compare(p.x, m[3].x + m[3].width + 6);
  mouseMove(m[0], 8, 10); wait(450); mouseMove(p, 8, 10); wait(450); compare(asked, []); compare(hovers, []); compare(p.tooltipText, "Layout: Flotante");
  mouseClick(p, 8, 10); compare(asked, ["layout of the piece"]); compare(p.tooltipText, "");
  mouseClick(p, 8, 10, Qt.RightButton); mouseClick(m[0], 8, 10, Qt.RightButton); compare(asked.slice(1), ["layout of the piece", "layout of 3"]); compare(Language.commands, []);
  barWindow.taskWorkspaceName = "special:notes"; mouseClick(m[3], 8, 10, Qt.RightButton); compare(asked.slice(-1), ["layout of special:notes"]);
  Appearance.barLook = "islands"; waitForPolish(test); wait(50); verify(p.bare); compare(p.width, Math.round(p.width));
 }
 function test_no_hint_over_what_a_click_opened() {
  plans(three); const m = maps();
  mouseMove(m[0], 8, 10); verify(m[0].tooltipText !== ""); mouseClick(m[0], 8, 10); compare(asked, ["windows"]); compare(m[0].tooltipText, "");
  mouseMove(test, 590, 35); verify(m[0].tooltipText !== "");
 }
 function icons(item) { let found = []; for (const c of item.children) { if (c.iconSource !== undefined && c.visible) found.push(c.iconSource); found = found.concat(icons(c)) } return found }
 function test_the_mix_shows_the_applications_and_islands_do_not() {
  plans(three); compare(icons(maps()[0]), []);
  Appearance.barLook = "mix"; waitForPolish(test); wait(250); let m = maps();
  compare(m[0].width, 46); compare(icons(m[0]).sort(), ["icon:0xa", "icon:0xb"]); compare(icons(m[1]), ["icon:0xc"]); compare(m[0].lit, false); verify(m[0].fill.a > 0); compare(m[1].fill.a, 0);
  Appearance.barLook = "islands"; waitForPolish(test); wait(250); m = maps(); compare(m[0].width, 34); compare(icons(m[0]), []);
 }
 function test_the_number_is_optional() {
  plans(three); AppearanceSettings.workspaceNameShown = true; waitForPolish(test); wait(50);
  const m = maps(); compare(m[1].x, Math.round(m[1].x)); verify(m[0].width > 44); compare(m[3].width, 18);
  mouseClick(m[0], m[0].width - 6, 10); verify(Language.commands[0].includes('address:0xb'));
 }
 function test_segments_survive_a_new_window() {
  const before = segments()[1]; windows({"4": ["foot", "other"]});
  verify(segments()[1] === before); compare(before.apps.shown, ["foot", "other"]);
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
 function test_the_pill_follows_the_workspace_to_a_special_one_too() {
  barWindow.taskWorkspaceName = "4"; compare(segments().map(s => s.selected), [false, true, false]);
  barWindow.taskWorkspaceName = "special:notes"; compare(segments().map(s => s.selected), [false, false, false, true]);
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
            shutil.copyfile(ROOT / 'core/WorkspaceMap.js', root / 'core/WorkspaceMap.js')
            for name in ('BarTile', 'BarPlate', 'StatusTile', 'BarCell'):
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            for name, body in {'AppIcon': 'property string iconSource; property size sourceSize',
                               'SurfaceEdge': 'property real radius; property real strength', 'ArchLogo': '',
                               'BarTooltip': 'property var target; property string text; property bool hovered',
                               'BusyCursor': 'property bool busy'}.items():
                (root / f'widgets/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            for name in ('WorkspaceGroup', 'WorkspaceMap', 'WorkspaceLayoutPiece', 'WorkspaceLayoutButton'):
                source = (ROOT / f'modules/bar/{name}.qml').read_text()
                source = source.replace('import Quickshell.Hyprland\n', '').replace('import Quickshell\n', '').replace('"../../', '"../')
                (root / f'bar/{name}.qml').write_text(source)
            (root / 'bar/Scope.qml').write_text('import QtQuick\nItem {}\n')
            (root / 'tst_capsule.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_capsule.qml')], text=True, errors='replace', capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
