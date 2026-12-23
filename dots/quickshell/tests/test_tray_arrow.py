"""The arrow that folds the bar's tray icons: where it sits, what it hides and what it remembers."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property color text: "white"; property color accent: "blue"; property color muted: "gray"; property color orange: "orange"; property color red: "red"; property bool busy: false; property string displayName: ""; function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) } function cycle() {}',
    'Appearance': 'property color hover: "gray"; property color pressed: "gray"; property string barLook: ""; readonly property bool barIslands: ["islands", "mix"].includes(barLook); property color barGlass: "gray"; property color barRim: "gray"; property color barActive: "blue"; property color barActiveRim: "blue"; property color selection: "blue"; property int barControlHeight: 20; property int barControlSpacing: 8; property string uiFont: "sans"',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false; property bool skyline: false',
    'Language': 'function t(s) { return s } function tr(es, en) { return es }',
    'BarLayout': 'property bool unlocked: false; property var saved: []; property var moved: []; property var preview: []; function arrange(keys) { return saved.filter(k => keys.includes(k)).concat(keys.filter(k => !saved.includes(k))) } function arrangeOutput(keys) { return keys } function publishPreview(output, side, items) { preview = items } function move(key, before, keys) { moved = keys }',
    'ControlCenter': 'property var drag: null; signal geometryRequested; signal barDrop(string id, string output, real globalX); function managed(k) { return false } function inBar(id) { return shown.includes(id) } property var shown: ["vpn", "volume", "clock"]; function barIdsFor(o) { return [] } function barKey(id) { return id } function arrangeBar(keys) { return keys } function controlIdForKey(k) { return k } function setRegion() {}',
    'AppearanceSettings': 'property string systemStatsMode: "compact"; property bool trayExpanded: true; function setTrayExpanded(v) { trayExpanded = v }',
    'PresentationMode': 'property bool active: false; property string description: ""',
    'UPower': 'property var displayDevice: ({isLaptopBattery: false, percentage: 0, state: 0}); property bool onBattery: false',
    'UPowerDeviceState': 'property int charging: 1',
    'SystemTray': 'property var list: []; readonly property var items: ({values: list})',
}
TEST = '''import QtQuick
import QtTest
import "core"
import "bar"
import "core/BarDefaults.js" as Defaults
TestCase {
 id: test; name: "TrayArrow"; when: windowShown; visible: true; width: 600; height: 40
 QtObject { id: bar; property var screen: ({name: "eDP-1"}); property var monitor: null; property int width: 1366; property Item contentItem: test }
 QtObject { id: desktop; property string audioIcon: "volume_up"; property var audioStatus: ({percentage: 5}); property string memory: "1"; property string cpu: "1"; property var disk: null; property var networkTraffic: null; property var metricHistory: ({download: [], upload: []}) }
 QtObject { id: service; property bool busy: false; property bool active: false; property var state: ({}); property bool available: false; property string summary: "off"; property bool enabled: false; property string error: ""; property bool upgrading: false; property string barIcon: ""; property string barLabel: ""; property string tooltip: ""; property var status: ({icon: "wifi"}); property bool shown: false; function dataFor(id) { return {} } }
 BarIslands { id: glass; surface: status; islands: status.islands }
 StatusModules { id: status; x: 100; barWindow: bar; desktop: desktop; hub: null; network: service; updates: service; sunset: service; vpn: service; bluetooth: service; controlProvider: service }
 function init() {
  BarLayout.unlocked = false; BarLayout.saved = []; DesktopStyle.deepin = false; AppearanceSettings.trayExpanded = true;
  SystemTray.list = [{id: "a", title: ""}, {id: "blueberry", title: ""}, {id: "b", title: ""}];
  settle();
 }
 function settle() { tryVerify(() => status.trayReveal === (status.trayFolded ? 0 : 1)); waitForPolish(test); wait(30) }
 function slots() { return status.children.filter(c => c.reorderKey !== undefined && c.visible).sort((a, b) => a.x - b.x) }
 function keys() { return slots().map(c => c.reorderKey) }
 function arrow() { return slots().find(c => c.reorderKey === "tray-toggle") }
 function test_a_click_hides_the_icons_and_another_brings_them_back() {
  compare(keys(), ["tray:a%3A", "tray:b%3A", "tray-toggle", "vpn", "volume", "clock"]);
  const wide = status.width, right = arrow().x + arrow().width; compare(arrow().control.icon, "chevron_right");
  mouseClick(arrow(), 8, 8); compare(AppearanceSettings.trayExpanded, false); settle();
  compare(keys(), ["tray-toggle", "vpn", "volume", "clock"]); compare(arrow().control.icon, "chevron_left");
  // Two 14 px icons and their gaps; nothing of them is left behind.
  compare(arrow().x, 0); compare(wide - status.width, 2 * (14 + 8));
  mouseClick(arrow(), 8, 8); compare(AppearanceSettings.trayExpanded, true); settle();
  compare(status.width, wide); compare(arrow().x + arrow().width, right); compare(slots()[0].opacity, 1);
 }
 function test_the_icons_slide_instead_of_jumping() {
  const wide = status.width; AppearanceSettings.trayExpanded = false; wait(60);
  verify(status.trayReveal > 0 && status.trayReveal < 1); waitForPolish(test);
  verify(status.width < wide && status.width > wide - 44); settle();
 }
 function test_it_follows_the_last_icon_where_the_user_put_them() {
  BarLayout.saved = ["volume", "tray:b%3A", "vpn", "tray:a%3A", "clock"]; settle();
  compare(keys(), ["volume", "tray:b%3A", "vpn", "tray:a%3A", "tray-toggle", "clock"]);
  AppearanceSettings.trayExpanded = false; settle(); compare(keys(), ["volume", "vpn", "tray-toggle", "clock"]);
 }
 function test_no_icons_no_arrow() {
  SystemTray.list = [{id: "blueberry", title: ""}]; settle(); compare(keys(), ["vpn", "volume", "clock"]);
 }
 function test_editing_the_bar_shows_the_tray_and_never_saves_the_arrow() {
  AppearanceSettings.trayExpanded = false; settle(); BarLayout.unlocked = true; settle();
  compare(keys(), ["tray:a%3A", "tray:b%3A", "vpn", "volume", "clock"]);
  status.drop("tray:a%3A", 500); tryVerify(() => BarLayout.moved.length > 0); verify(!BarLayout.moved.includes("tray-toggle"));
  verify(!BarLayout.preview.some(item => item.key === "tray-toggle"));
 }
 // Skyline: every control is a tile, and what has a level fills it.
 function control(key) { return slots().find(c => c.reorderKey === key).control }
 function plate(key) { return control(key).children.find(c => c.filled !== undefined) }
 function test_skyline_controls_are_tiles_filled_to_their_level() {
  ControlCenter.shown = ["vpn", "volume", "ram", "cpu", "battery", "network-speed", "clock"];
  UPower.displayDevice = {isLaptopBattery: true, percentage: .15, state: 0}; UPower.onBattery = true;
  desktop.memory = "93"; desktop.cpu = "7"; DesktopStyle.skyline = true; Appearance.barLook = "glass"; settle();
  for (const key of ["vpn", "volume", "ram", "cpu", "battery", "network-speed"]) { verify(plate(key).visible, key); compare(plate(key).height, 18) }
  compare(plate("ram").level, .93); compare(plate("cpu").level, .07); compare(plate("volume").level, .05); compare(plate("vpn").level, -1);
  compare(plate("ram").tone, Theme.orange); compare(plate("cpu").tone, Theme.text); compare(plate("battery").tone, Theme.orange);
  compare(control("battery").label, "15"); compare(control("battery").icon, "battery_full");
  const wide = control("cpu").width; desktop.cpu = "42"; settle(); compare(control("cpu").width, wide);
  desktop.memory = "—"; settle(); compare(plate("ram").level, -1); compare(plate("ram").tone, Theme.text);
  desktop.audioStatus = {percentage: 40, alt: "mute"}; compare(plate("volume").level, -1);
  UPower.onBattery = false; compare(plate("battery").tone, Theme.text); compare(control("battery").icon, "bolt");
  // The arrow has no tile until the pointer is on it.
  compare(plate("tray-toggle").base.a, 0);
  DesktopStyle.skyline = false; Appearance.barLook = ""; settle(); verify(!plate("ram").visible); compare(control("battery").label, "");
  desktop.memory = "1"; desktop.cpu = "1"; desktop.audioStatus = {percentage: 5}; UPower.displayDevice = {isLaptopBattery: false, percentage: 0, state: 0};
  ControlCenter.shown = ["vpn", "volume", "clock"];
 }
 // The islands follow the order the user gave the bar, with the system together.
 function drawn() { return glass.children.filter(c => c.modelData !== undefined && c.visible).sort((a, b) => a.x - b.x) }
 function test_islands_hold_their_controls() {
  ControlCenter.shown = ["vpn", "volume", "ram", "cpu", "disk", "clock"]; DesktopStyle.skyline = true; Appearance.barLook = "islands";
  BarLayout.saved = ["ram", "tray:a%3A", "tray:b%3A", "vpn", "cpu", "volume", "disk", "clock"]; settle();
  compare(keys(), ["ram", "cpu", "disk", "tray:a%3A", "tray:b%3A", "tray-toggle", "vpn", "volume", "clock"]);
  let both = drawn(); compare(both.map(r => r.modelData.kind), ["system", "controls"]);
  // Each one reaches from the first of its controls to the last, inside the bar's room, and they do not touch.
  const at = key => slots().find(c => c.reorderKey === key);
  compare(both[0].x, status.x); compare(both[0].x + both[0].width, status.x + at("disk").x + at("disk").width + 6);
  compare(both[1].x - both[0].x - both[0].width, 8); verify(status.x + at("clock").x >= both[1].x + both[1].width);
  verify(plate("ram").lined); compare(plate("ram").share, 0); verify(!plate("vpn").lined);
  AppearanceSettings.trayExpanded = false; settle(); both = drawn(); compare(both[1].modelData.first, "tray-toggle"); compare(both[1].x - both[0].x - both[0].width, 8);
  // Editing shows the order as it is saved.
  BarLayout.unlocked = true; settle(); compare(keys().slice(0, 4), ["ram", "tray:a%3A", "tray:b%3A", "vpn"]); compare(drawn().length, 5); BarLayout.unlocked = false;
  // The mix draws the system as columns, side by side.
  Appearance.barLook = "mix"; settle(); compare(control("ram").width, 10); compare(at("cpu").x - at("ram").x, 12); verify(!plate("ram").visible);
  Appearance.barLook = "glass"; settle(); compare(drawn(), []); compare(keys().slice(0, 2), ["ram", "tray-toggle"]);
  DesktopStyle.skyline = false; Appearance.barLook = ""; ControlCenter.shown = ["vpn", "volume", "clock"]; settle();
 }
 function test_deepin_keeps_its_own_arrow() {
  DesktopStyle.deepin = true; settle(); compare(keys(), ["vpn", "volume", "clock"]);
  status.deepinExpanded = true; settle(); compare(keys(), ["tray:a%3A", "tray:b%3A", "vpn", "volume", "clock"]); status.deepinExpanded = false;
 }
}
'''


class TrayArrowTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_arrow(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'bar'):
                (root / folder).mkdir()
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            for name in ('BarDefaults', 'BarIslands', 'BarPreview', 'BluetoothLogic', 'NetworkRate'):
                shutil.copyfile(ROOT / f'core/{name}.js', root / f'core/{name}.js')
            for name in ('BarTile', 'BarPlate', 'BarCell', 'StatusTile', 'RingMetric', 'BarReorderItem'):
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            for name, body in {'SurfaceEdge': 'property real radius; property real strength',
                               'BarTooltip': 'property var target; property string text; property bool hovered',
                               'BusyCursor': 'property bool busy', 'ControlCenterGlyph': '',
                               'BatteryGlyph': 'property bool charging; property real percentage; property bool plugged'}.items():
                (root / f'widgets/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            (root / 'bar/TrayItem.qml').write_text('import QtQuick\nItem { property var item; property var barWindow; signal menuRequested(var item, real positionX); implicitWidth: 14; implicitHeight: 20 }\n')
            (root / 'bar/BarClock.qml').write_text('import QtQuick\nItem { property bool compact; signal calendarRequested(var item); signal notificationsRequested(var item); signal pointed(string tab); signal menuRequested(var item); implicitWidth: 60; implicitHeight: 20 }\n')
            for name in ('NetworkSpark', 'BarIslands'):
                (root / f'bar/{name}.qml').write_text((ROOT / f'modules/bar/{name}.qml').read_text().replace('"../../', '"../'))
            source = (ROOT / 'modules/bar/StatusModules.qml').read_text()
            for line in ('import Quickshell\n', 'import Quickshell.Services.UPower\n', 'import Quickshell.Services.SystemTray\n'):
                source = source.replace(line, '')
            source = source.replace('"../../', '"../').replace('model: SystemTray.items\n', 'model: SystemTray.items.values\n')
            (root / 'bar/StatusModules.qml').write_text(source)
            (root / 'tst_tray.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_tray.qml')], text=True, capture_output=True, timeout=30,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertNotIn('TypeError', result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
