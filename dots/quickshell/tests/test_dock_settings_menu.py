"""The right-click menu of the dock: three everyday options and the way to the rest."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; property color muted: "gray"; property color red: "red"; readonly property color onAccent: Qt.rgba(1, 1, 1, 1)',
    'Appearance': 'property string uiFont: "sans"; function menuInk(h, c) { return c }',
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
 id: test; name: "DockSettingsMenu"; when: windowShown; visible: true; width: 420; height: 200
 Item { id: dock; property bool horizontal: true; property Item contentItem: dock; width: 420; height: 200 }
 DockSettingsMenu { id: menu; dockWindow: dock; width: implicitWidth; height: implicitHeight }
 SignalSpy { id: settings; target: menu; signalName: "settingsRequested" }
 function choose(id) { menu.open(dock, 200, 100); waitForPolish(test); const row = findChild(menu, "dock-setting-" + id); mouseClick(row, 60, 12); wait(30) }
 function test_options_and_the_way_to_the_rest() {
  choose("hide"); verify(DockConfig.autoHide); verify(!menu.visible); compare(settings.count, 0);
  choose("zoom"); verify(!DockConfig.magnificationEnabled);
  choose("position"); verify(menu.visible); verify(menu.positionOpen);
  choose("more"); compare(settings.count, 1); verify(!menu.visible);
 }
 function test_every_row_fits() {
  menu.open(dock, 200, 100); waitForPolish(test); const row = findChild(menu, "dock-setting-more");
  verify(row.mapToItem(menu, 0, row.height).y <= menu.mainHeight - 4);
 }
}
'''


class DockSettingsMenuTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_menu(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'modules/dock'):
                (root / folder).mkdir(parents=True)
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            (root / 'widgets/MenuSurface.qml').write_text('import QtQuick\nItem { property int legacyRadius }\n')
            (root / 'modules/dock/PopupWindow.qml').write_text('import QtQuick\nItem { property color color; property bool grabFocus }\n')
            source = (ROOT / 'modules/dock/DockSettingsMenu.qml').read_text().replace('import Quickshell\n', '')
            source = '\n'.join(line for line in source.splitlines() if not line.startswith('    anchor.'))
            (root / 'modules/dock/DockSettingsMenu.qml').write_text(source)
            (root / 'tst_menu.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_menu.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
