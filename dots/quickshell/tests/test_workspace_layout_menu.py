"""The menu of layouts: closes by itself on hover, stays after a click, and has the number in Skyline."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; property color muted: "gray"; property color red: "red"',
    'Appearance': 'property color hover: "gray"; property color selection: "blue"; property color divider: "gray"; property string uiFont: "sans"; function menuFill(h, c) { return c } function menuInk(h, c) { return c }',
    'DesktopStyle': 'property bool i3: false; property bool deepin: false; property bool skyline: true; function popupY(a, b, c) { return 0 }',
    'Language': 'function t(s) { return s } function tr(es, en) { return es }',
    'AppearanceSettings': 'property bool ready: true; property bool workspaceNameShown: false; function setWorkspaceNameStyle(k, v) { if (k === "workspaceNameShown") workspaceNameShown = v }',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "panels"
TestCase {
 id: test; name: "WorkspaceLayoutMenu"; when: windowShown; visible: true; width: 400; height: 420
 QtObject {
  id: state; property string mode: "auto"; property bool busy: false; property string error: ""; property string contextKey: "a"
  property var layouts: [{id: "auto", name: "Flotante", icon: "a", detail: ""}, {id: "dwindle", name: "Dwindle", icon: "b", detail: ""}]
  property var chosen: []
  function refresh() {} function choose(m) { chosen = chosen.concat([m]); busy = true }
 }
 WorkspaceLayoutMenu { id: menu; barWindow: ({width: 400, height: 24}); state: state; width: implicitWidth; height: implicitHeight }
 function find(item, test) { for (const c of item.children) { if (test(c)) return c; const f = find(c, test); if (f) return f } return null }
 function row(name) { return find(menu, c => c.Accessible.name === name && c.modelData !== undefined) }
 function open(pinned) { menu.visible = false; menu.pinned = pinned; menu.visible = true; waitForPolish(test); wait(30) }
 function init() { mouseMove(test, 390, 415); state.busy = false; state.error = ""; state.chosen = []; menu.dismissedAt = 0; menu.triggerHovered = false; DesktopStyle.skyline = true }
 function grab() { return find(menu, c => c.objectName === "focus-grab") }
 function test_on_hover_it_leaves_with_the_pointer() {
  menu.triggerHovered = true; open(false); verify(!grab().active); wait(400); verify(menu.visible);
  menu.triggerHovered = false; tryVerify(() => !menu.visible);
 }
 function test_after_a_click_it_stays_until_a_choice() {
  open(true); verify(grab().active); wait(450); verify(menu.visible);
  mouseClick(row("Dwindle"), 60, 20); compare(state.chosen, ["dwindle"]); verify(menu.visible);
  state.busy = false; verify(!menu.visible); verify(!grab().active); verify(!menu.justDismissed());
  // A failure is shown, not hidden.
  open(true); state.busy = true; state.error = "no"; state.busy = false; wait(400); verify(menu.visible);
 }
 function test_a_click_outside_closes_it_once() {
  open(true); grab().cleared(); verify(!menu.visible); verify(menu.justDismissed()); wait(400); verify(!menu.justDismissed());
 }
 function test_another_workspace_closes_it() { open(true); state.contextKey += "b"; verify(!menu.visible) }
 function test_it_only_offers_layouts() {
  open(true); verify(!find(menu, c => /snap/i.test(c.text || ""))); compare(row("Flotante").height, row("Dwindle").height);
 }
 function test_the_number_is_for_the_plans_of_skyline() {
  open(true); const number = find(menu, c => c.objectName === "workspace-number"); verify(number.visible);
  mouseClick(number, 60, 10); verify(AppearanceSettings.workspaceNameShown); verify(menu.visible); mouseClick(number, 60, 10); verify(!AppearanceSettings.workspaceNameShown);
  const tall = menu.implicitHeight; DesktopStyle.skyline = false; waitForPolish(test); wait(30); verify(!number.visible); verify(menu.implicitHeight < tall - 32);
 }
}
'''


class WorkspaceLayoutMenuTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_menu(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'panels'):
                (root / folder).mkdir()
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            for name, body in {'MenuSurface': 'property int legacyRadius', 'BarReveal': 'property bool shown', 'BusyCursor': 'property bool busy',
                               'DesktopButton': 'property string text; signal clicked'}.items():
                (root / f'widgets/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            (root / 'panels/PopupWindow.qml').write_text('import QtQuick\nItem { property color color; property bool grabFocus }\n')
            (root / 'panels/HyprlandFocusGrab.qml').write_text('import QtQuick\nItem { objectName: "focus-grab"; property bool active: false; property var windows: []; signal cleared }\n')
            source = (ROOT / 'panels/WorkspaceLayoutMenu.qml').read_text().replace('import Quickshell.Hyprland\n', '').replace('import Quickshell\n', '')
            source = '\n'.join(line for line in source.splitlines() if not line.strip().startswith(('anchor.window', 'anchor.rect')))
            (root / 'panels/WorkspaceLayoutMenu.qml').write_text(source)
            (root / 'tst_menu.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_menu.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
