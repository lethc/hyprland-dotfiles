"""The right-click menu of an application of the dock: its own actions, recent files and windows."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; property color muted: "gray"; property color red: "red"; readonly property color onAccent: Qt.rgba(1, 1, 1, 1)',
    'Appearance': 'property string uiFont: "sans"; property color hover: "gray"; property color hairline: "gray"; property color panel: "white"; property color divider: "gray"; function menuInk(h, c) { return c } function menuFill(h, c) { return c }',
    'DesktopStyle': 'property bool i3: false',
    'Language': 'function t(s) { return s } function tr(es, en) { return es }',
    'DockConfig': 'property bool ready: true; property string error: ""; property bool autoHide: false; property bool magnificationEnabled: true; property string position: "bottom"; '
                  'function setAutoHide(v) { autoHide = v } function setMagnificationEnabled(v) { magnificationEnabled = v } function setPosition(v) { position = v }',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "modules/dock"
TestCase {
 id: test; name: "DockMenu"; when: windowShown; visible: true; width: 420; height: 500
 Item { id: dock; property bool horizontal: true; property Item contentItem: dock; property var recentFiles: [{path: "/tmp/plan.pdf", name: "plan.pdf", apps: [{name: "opera-gx", exec: "x"}]}]; width: 420; height: 200 }
 QtObject {
  id: state; property string error: ""; property var pins: []; property var calls: []; property var open: []
  property var app: ({id: "opera-gx", name: "Opera GX", command: ["opera-gx"], actions: [{id: "new-window", name: "New Window", command: ["opera-gx", "--new-window"]},
   {id: "new-private-window", name: "New Private Window", command: ["opera-gx"]}, {id: "news", name: "A longer name for one of its actions, much longer", command: ["opera-gx", "news"]}]})
  function log() { calls = calls.concat([Array.from(arguments).filter(v => v !== undefined)]) }
  function windowsFor(id) { return open } function findEntry(id) { return id === "opera-gx" ? app : null } function isRecentExcluded(id) { return false } function isMinimized(w) { return false }
  function launch(id, action) { log("launch", id, action) } function openFile(id, path) { log("file", id, path) } function closeWindow(w) { log("close", w.title) } function activate(w) { log("activate", w.title) }
 }
 DockMenu { id: menu; dockWindow: dock; state: state; width: implicitWidth; height: implicitHeight }
 function init() { state.calls = []; state.open = [] }
 function show(id) { menu.open({kind: "app", appId: id, name: id}, dock); waitForPolish(test); wait(30) }
 function named(name) { return menu.rows.find(row => row.name === name) }
 function test_actions_of_the_application() {
  show("opera-gx"); compare(menu.rows.filter(row => row.action).map(row => row.name), ["Nueva ventana privada", "A longer name for one of its actions, much longer"]);
  verify(menu.implicitWidth > 252 && menu.implicitWidth <= 340);
  mouseClick(findChild(menu, "dock-action-new-private-window"), 60, 12); compare(state.calls, [["launch", "opera-gx", "new-private-window"]]); verify(!menu.visible);
 }
 function test_recent_files() {
  show("opera-gx"); mouseClick(findChild(menu, "dock-file-/tmp/plan.pdf"), 60, 12); compare(state.calls, [["file", "opera-gx", "/tmp/plan.pdf"]]);
  dock.recentFiles = []; show("opera-gx"); verify(!menu.rows.some(row => row.header)); compare(menu.rows.filter(row => row.separator).length, 1);
 }
 function test_another_window_uses_the_applications_own_way() {
  show("opera-gx"); named("Abrir nueva ventana").run(); verify(!named("Cerrar todas las ventanas (2)"));
  state.open = [{title: "a"}, {title: "b"}]; named("Abrir nueva ventana").run(); named("Cerrar todas las ventanas (2)").run();
  compare(state.calls, [["launch", "opera-gx"], ["launch", "opera-gx", "new-window"], ["close", "a"], ["close", "b"]]);
 }
 function test_an_application_without_entry_and_lines_that_do_nothing() {
  show("class:x"); verify(!menu.rows.some(row => row.action || row.header || row.separator));
  show("opera-gx"); mouseClick(menu, 60, 34 + 3 * 24 + 4); verify(menu.visible); compare(state.calls, []);
  compare(menu.implicitHeight, 42 + menu.rows.reduce((sum, row) => sum + (row.separator ? 9 : 24), 0)); // CAPTURE
 }
}
'''


class DockMenuTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_menu(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'modules/dock', 'services'):
                (root / folder).mkdir(parents=True)
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            (root / 'widgets/MenuSurface.qml').write_text('import QtQuick\nRectangle { property int legacyRadius }\n')
            (root / 'services/DockActions.js').write_text((ROOT / 'services/DockActions.js').read_text())
            (root / 'modules/dock/PopupWindow.qml').write_text('import QtQuick\nItem { property color color; property bool grabFocus }\n')
            source = (ROOT / 'modules/dock/DockMenu.qml').read_text().replace('import Quickshell\n', '')
            source = '\n'.join(line for line in source.splitlines() if not line.startswith('    anchor.'))
            (root / 'modules/dock/DockMenu.qml').write_text(source)
            (root / 'tst_menu.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_menu.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
