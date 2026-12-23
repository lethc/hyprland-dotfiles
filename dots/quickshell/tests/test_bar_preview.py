"""The preview of the bar in Settings: drawn as the Skyline bar is, in each of its themes."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path('/usr/lib/qt6/bin/qmltestrunner')

SINGLETONS = {
    'Theme': 'property var colors: ({}); property color text: "#111111"; property color background: "#eeeeee"; property color accent: "blue"; property color muted: "gray"; property color blue: "blue"; property color surface: "white"; property color surfaceAlt: "silver"; property color orange: "orange"; property color red: "red"; function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) } function contrast(a, b) { return 1 }',
    'Appearance': 'property bool light: true; property int barHeight: 24; property color bar: "white"; property color panel: "white"; property color divider: "gray"; property color deepinTop: "gray"; property color deepinBottom: "gray"; property color hover: "gray"; property color pressed: "gray"; property string barLook: "glass"; readonly property bool barIslands: ["islands", "mix"].includes(barLook); property color barGlass: "gray"; property color barRim: "gray"; property color barActive: "blue"; property color barActiveRim: "blue"; property int barControlHeight: 20; property string uiFont: "sans"; function menuInk(h, c) { return c } function menuFill(h, c) { return c }',
    'DesktopStyle': 'property bool i3: false; property bool kali: false; property bool deepin: false; property bool bottom: false; property bool skyline: true',
    'Language': 'property bool english: false; function t(s) { return s } function tr(es, en) { return es }',
    'BarLayout': 'property bool ready: true; property bool unlocked: false; property var previews: ({}); function arrange(keys) { return keys } function arrangeOutput(keys) { return keys } function setUnlocked(v) { unlocked = v }',
    'BarBackdropState': 'property string material: "gradient"; property var strips: ({}); function stripFor(o) { return strips[o] ?? null }',
    'ControlCenter': 'function barIdsFor(o) { return ["volume", "clock"] } function barKey(id) { return id } function controlIdForKey(k) { return k } function moveBarControl() {}',
    'AppearanceSettings': 'property string barMaterial: "gradient"; property string systemStatsMode: "compact"; property bool trayExpanded: true; property bool workspaceNameShown: false; property bool workspaceNameBold: false; property bool workspaceNameItalic: false; property bool workspaceNameOutline: false; property string workspaceNameMode: "text"',
}
TEST = r"""import QtQuick
import QtTest
import "core"
import "widgets"
import "core/BarPreview.js" as Preview
TestCase {
 id: test; name: "BarPreview"; when: windowShown; visible: true; width: 900; height: 200
 QtObject { id: provider; function dataFor(id) { return {name: id, icon: "apps"} } }
 BarCell { id: vpn; y: -100; icon: "shield"; label: "VPN"; active: true; ink: "blue"; level: .4; padding: 8 }
 RingMetric { id: cpu; y: -100; metricKey: "cpu"; title: "CPU"; label: "93%"; symbol: "speed"; value: .93; tiled: true }
 SettingsBarPreview { id: preview; width: 880; height: 64; output: "eDP-1"; provider: provider }
 SettingsBarPreview { id: silent; y: 100; width: 880; height: 64; output: "HDMI-A-1"; provider: provider }
 function window(address, x, active) { return {address: address, at: [x, 24], size: [600, 700], floating: false, fullscreen: false, hidden: false, order: 0, active: active} }
 function leftSide(apps, labels) {
  return Preview.leftItems(false, "I", "", "").map(item => Object.assign(item, {look: ({
   "left:workspaces": {kind: "spaces", current: "2", area: {x: 0, y: 24, width: 1366, height: 744}, layout: {name: "Flotante", shortName: "Libre", icon: "filter_none"},
     spaces: [{name: "1", label: "I", icon: "", windows: []}, {name: "2", label: "II", icon: "", windows: [window("0x1", 0, true), window("0x2", 700, false)]}, {name: "special:notes", label: "Notas", icon: "sticky_note_2", windows: []}]},
   "left:applications": {kind: "apps", named: apps.length - 1, apps: apps.map((name, i) => ({name: name, icon: "", width: 90, active: i === apps.length - 1}))},
   "left:menu": {kind: "menu", labels: labels}})[item.key] ?? null}));
 }
 function rightSide(value) {
  const item = (key, look, rest) => Object.assign({key: key, id: key.startsWith("tray:") ? "" : key, name: key, icon: "apps", look: look}, rest);
  return [item("tray:a", null), item("cpu", Object.assign(Preview.look(cpu), {value: value})), item("vpn", Preview.look(vpn)), item("ram", Preview.look(cpu)),
   item("battery", null, {absent: true}), item("network-speed", {kind: "rate", download: [1, 2], upload: [1]}), item("clock", null)];
 }
 function show(value) { BarLayout.previews = {"eDP-1": {left: leftSide(["Zen", "Foot"], ["Archivo"]), right: rightSide(value ?? .93)}}; settle() }
 function settle() { waitForPolish(test); wait(40) }
 function init() { BarLayout.unlocked = false; AppearanceSettings.trayExpanded = true; Appearance.barLook = "glass"; DesktopStyle.skyline = true; BarBackdropState.strips = {}; show() }
 function all(item, wanted) { let found = wanted(item) ? [item] : []; for (const child of item.children) found = found.concat(all(child, wanted)); return found }
 function slots(from) { return all(from ?? preview, c => c.reorderKey !== undefined && c.modelData !== undefined && c.visible && c.modelData.key !== undefined) }
 function keys(from) { return slots(from).map(c => c.reorderKey) }
 function slot(key) { return slots().find(c => c.reorderKey === key) }
 function plates(key) { return all(slot(key), c => c.filled !== undefined && c.visible) }
 function islands() { return all(preview, c => String(c.objectName).startsWith("bar-island-") && c.visible).map(c => c.objectName.slice(11)) }

 function test_it_copies_the_controls_of_the_bar() {
  compare(plates("vpn")[0].active, true); compare(plates("vpn")[0].level, .4); compare(plates("cpu")[0].level, .93); compare(plates("cpu")[0].tone, Theme.orange);
  compare(slot("vpn").width, Math.ceil(vpn.implicitWidth)); compare(slot("cpu").width, Math.ceil(cpu.implicitWidth));
  compare(slot("vpn").height, 20); compare(plates("vpn")[0].height, 18); compare(islands(), []);
  verify(all(slot("clock"), c => c.objectName === "clock-stub").length === 1);
  verify(all(slot("left:applications"), c => c.text === "Foot" && c.visible).length === 1); verify(all(slot("left:applications"), c => c.text === "Zen" && c.visible).length === 0);
 }
 function test_the_workspaces_are_plans_with_the_current_one_marked() {
  const maps = all(slot("left:workspaces"), c => c.workspace !== undefined && c.pieces !== undefined);
  compare(maps.map(m => m.workspace), ["1", "2", "special:notes"]); compare(maps.map(m => m.selected), [false, true, false]);
  compare(maps[1].pieces.length, 2); compare(maps[2].icon, "sticky_note_2");
  verify(all(slot("left:workspaces"), c => c.text === "Libre").length === 1);
 }
 function test_locked_it_is_what_the_screen_shows() {
  compare(keys(), ["left:arch", "left:workspaces", "left:applications", "left:menu", "tray:a", "tray-toggle", "cpu", "vpn", "ram", "network-speed", "clock"]);
  AppearanceSettings.trayExpanded = false; settle(); verify(!keys().includes("tray:a")); verify(keys().includes("tray-toggle"));
  BarLayout.previews = {"eDP-1": {left: leftSide([], []), right: rightSide(.5)}}; settle(); compare(keys().slice(0, 3), ["left:arch", "left:workspaces", "tray-toggle"]);
  // To move them, all of them where they were put, and never the arrow.
  Appearance.barLook = "islands"; BarLayout.unlocked = true; settle();
  compare(keys(), ["left:arch", "left:workspaces", "left:applications", "left:menu", "tray:a", "cpu", "vpn", "ram", "battery", "network-speed", "clock"]);
 }
 function test_islands_and_mix() {
  Appearance.barLook = "islands"; settle();
  compare(keys().slice(4), ["cpu", "ram", "network-speed", "tray:a", "tray-toggle", "vpn", "clock"]); compare(islands(), ["spaces", "system", "controls"]);
  const wide = slot("cpu").width; Appearance.barLook = "mix"; settle();
  compare(slot("cpu").width, 10); verify(wide > 10); compare(slot("ram").x - slot("cpu").x, 12); compare(islands(), ["spaces", "system", "controls"]);
 }
 function test_a_new_reading_keeps_the_items() {
  const before = slot("cpu"), map = all(preview, c => c.workspace === "2")[0];
  show(.2); compare(slot("cpu"), before); compare(plates("cpu")[0].level, .2); compare(all(preview, c => c.workspace === "2")[0], map);
 }
 function test_the_wallpaper_and_the_ink_of_the_bar() {
  const picture = () => all(preview, c => c.sourceSize !== undefined && c.fillMode === Image.PreserveAspectCrop && c.visible);
  compare(String(picture()[0].source), "");
  BarBackdropState.strips = {"eDP-1": {mean: .01, low: .01, high: .01, image: "/tmp/a #1.png"}}; settle();
  compare(String(picture()[0].source), "file:///tmp/a %231.png"); verify(preview.inkPlan.dark); verify(preview.inkPlan.flip); verify(!silent.inkPlan.flip);
 }
 function test_a_bar_that_has_not_answered_shows_its_icons() {
  compare(keys(silent), ["left:arch", "left:workspaces", "left:applications", "left:menu", "volume", "clock"]); verify(slots(silent).every(s => s.width > 0));
 }
 function test_the_other_styles_keep_their_icons() {
  DesktopStyle.skyline = false; settle(); verify(!keys().includes("tray-toggle")); compare(slot("vpn").width, 22); compare(slot("vpn").height, 26); compare(plates("vpn"), []);
 }
}
"""
STUBS = {
    'widgets': {'SurfaceEdge': 'property real radius; property real strength', 'BarTooltip': 'property var target; property string text; property bool hovered',
                'BusyCursor': 'property bool busy', 'ControlCenterGlyph': '', 'ArchLogo': '', 'AppIcon': 'property var iconSource; property size sourceSize',
                'ControlToolTip': 'property string text', 'MenuSurface': 'property real legacyRadius; property color color'},
    'modules/bar': {'BarClock': 'objectName: "clock-stub"; implicitWidth: 60; implicitHeight: 20'},
}


class BarPreviewTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test is unavailable')
    def test_preview(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'modules/bar'):
                (root / folder).mkdir(parents=True)
            for name, body in SINGLETONS.items():
                (root / f'core/{name}.qml').write_text(f'pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}\n')
            (root / 'core/qmldir').write_text(''.join(f'singleton {name} 1.0 {name}.qml\n' for name in SINGLETONS))
            for name in ('BarDefaults', 'BarInk', 'BarIslands', 'BarPreview', 'TaskbarFit', 'WorkspaceMap'):
                shutil.copyfile(ROOT / f'core/{name}.js', root / f'core/{name}.js')
            for name in ('SettingsBarPreview', 'SettingsBarPreviewRow', 'BarInkLayer', 'BarInkShader', 'BarTile', 'BarPlate', 'BarCell', 'StatusTile', 'RingMetric', 'BarSurface', 'BarFadeFill', 'BarGlassLayers'):
                shutil.copyfile(ROOT / f'widgets/{name}.qml', root / f'widgets/{name}.qml')
            for name in ('BarPreviewPiece', 'BarPreviewBackdrop', 'BarIslands', 'NetworkSpark', 'WorkspaceMap', 'WorkspaceLayoutPiece'):
                shutil.copyfile(ROOT / f'modules/bar/{name}.qml', root / f'modules/bar/{name}.qml')
            for folder, stubs in STUBS.items():
                for name, body in stubs.items():
                    (root / f'{folder}/{name}.qml').write_text(f'import QtQuick\nItem {{ {body} }}\n')
            (root / 'tst_preview.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_preview.qml')], text=True, errors='replace', capture_output=True, timeout=60,
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen', 'QT_QUICK_BACKEND': 'software'})
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            for problem in ('TypeError', 'ReferenceError', 'Binding loop', 'Unable to assign'):
                self.assertNotIn(problem, output)


if __name__ == '__main__':
    unittest.main()
