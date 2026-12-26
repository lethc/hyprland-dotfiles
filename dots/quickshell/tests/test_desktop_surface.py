"""Desktop surface gestures with stub singletons: select, drag, drop and organise."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path(os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'))

STORE = r'''import QtQuick
import "services/DesktopLayout.js" as Layout
import "services/Countdowns.js" as Countdowns
QtObject {
    property var items: []
    property var calls: []
    property var preferences: ({})
    property var cutNames: []
    property var templates: []
    property bool clipboardHasFiles: false
    property bool clipboardHasImage: false
    property string error: ""
    readonly property bool autoArrange: preferences.autoArrange === true
    readonly property int iconSizeIndex: 1
    readonly property bool organized: preferences.organized === true
    readonly property var categories: Object.assign({}, Layout.DEFAULT_CATEGORIES, preferences.categories || {})
    readonly property bool hideShortcut: true
    readonly property string labelStyle: preferences.labelStyle || "classic"
    readonly property bool collectionsHidden: organized && preferences.collectionsHidden === true
    readonly property var collapsed: ({})
    readonly property string sort: "name"
    readonly property var positions: preferences.positions || ({})
    readonly property var order: preferences.order || []
    readonly property var excluded: preferences.excluded || []
    readonly property var monitorNames: ["DP-1"]
    readonly property string iconScreen: "DP-1"
    property string activeOutput: ""
    function positionsOn(output) { return positions; }
    function orderOn(output) { return order; }
    function ownsIcons(output) { return true; }
    function placesNewFiles(output) { return true; }
    function countdownPositionOn(output) { return countdownPosition; }
    readonly property var settings: ({organized: organized, categories: categories, excluded: excluded})
    property var countdowns: []
    readonly property var countdown: preferences.countdown || ({enabled: false})
    readonly property bool countdownEnabled: countdown.enabled !== false
    readonly property string countdownStyle: Countdowns.styleOf(countdown.style)
    readonly property string countdownSize: Countdowns.sizeOf(countdown.size)
    readonly property var countdownPosition: Countdowns.positionOf(countdown.position)
    readonly property var countdownHidden: countdown.hidden || []
    readonly property var visibleCountdowns: countdowns.filter(item => !countdownHidden.includes(item.id))
    function setCountdown(patch) { update({countdown: Object.assign({}, countdown, patch)}); }
    function setCountdownEnabled(v) { setCountdown({enabled: v}); }
    function setCountdownStyle(v) { setCountdown({enabled: true, style: v}); }
    function setCountdownSize(v) { setCountdown({size: v}); }
    function setCountdownPosition(x, y) { setCountdown({position: [x, y]}); }
    function setCountdownVisible(id, v) { setCountdown({hidden: countdownHidden.filter(o => o !== id).concat(v ? [] : [id])}); }
    function openTickTick() { log("ticktick", []); }
    signal countdownsRefreshRequested()
    signal countdownSettingsRequested()
    signal settingsRequested()
    signal created(string name, bool rename, var cell)
    signal renamed(string from, string to)
    signal pasted(var names, var cell)
    function log(name, args) { calls = calls.concat([{name: name, args: args}]); }
    function update(p) { preferences = Object.assign({}, preferences, p); }
    function setLayout(p, o, e) { const x = {}; if (p !== undefined) x.positions = p; if (o !== undefined) x.order = o; if (e !== undefined) x.excluded = e; update(x); }
    function organize() { update({organized: true, excluded: []}); }
    function toggleCollections() { update({collectionsHidden: !collectionsHidden}); }
    function setSort(v) {} function toggleCollapsed(id) {} function ungroup() { update({organized: false}); }
    function iconSource(item) { return ""; }
    function open(n) { log("open", n); }
    function trash(n) { log("trash", n); }
    function rename(n, v) { log("rename", [n, v]); }
    function moveInto(n, f) { log("move", [n, f]); }
    function copy(n) { log("copy", n); } function cut(n) { log("cut", n); } function paste(c) { log("paste", c); }
    function newFolder(c) { log("newFolder", c); } function refresh() { log("refresh", []); }
}
'''

TEST = r'''import QtQuick
import QtTest
import "modules/desktop"
TestCase {
    id: test
    name: "DesktopSurface"
    when: windowShown
    visible: true
    width: 1200
    height: 700
    MockStore { id: store }
    DesktopSurface { id: desk; anchors.fill: parent; store: store; focus: true }
    SignalSpy { id: countdownMenu; target: desk; signalName: "countdownMenuRequested" }

    function countdown(id, days) { return {id: id, name: id, color: "#92D0FF", icon: "", remark: "", date: "2027-01-01", days: days, repeats: false, progress: .5}; }
    function showCountdowns(patch) {
        store.countdowns = [countdown("one", 1), countdown("two", 7), countdown("three", 66), countdown("four", 2930)];
        store.preferences = {positions: {}, countdown: patch || {}};
        wait(30);
        return findChild(desk, "desktop-countdowns");
    }
    function test_countdown_widget_shows_every_style() {
        const widget = showCountdowns();
        compare(store.countdownStyle, "list");
        const sizes = {};
        for (const style of ["list", "card", "mosaic", "rings", "timeline", "number"]) {
            store.setCountdownStyle(style);
            wait(30);
            verify(widget.visible && widget.width > 100 && widget.height > 80, style);
            sizes[style] = widget.width + "x" + widget.height;
            // In its corner, whatever its size.
            compare(widget.x + widget.width, desk.width - 16, style);
            compare(widget.y, 16, style);
        }
        compare(new Set(Object.values(sizes)).size, 6);
        store.setCountdownStyle("card");
        store.setCountdownSize("large");
        wait(30);
        compare(widget.width, 230);
        store.setCountdownEnabled(false);
        verify(!widget.visible);
        store.setCountdownEnabled(true);
        store.countdowns = [];
        verify(!widget.visible);
    }
    function test_countdown_widget_turns_with_the_wheel() {
        const widget = showCountdowns({style: "card"});
        const number = findChild(widget, "countdown-number");
        compare(number.text, "1");
        mouseWheel(widget, 50, 50, 0, -120);
        compare(number.text, "7");
        mouseWheel(widget, 50, 50, 0, 240);
        compare(number.text, "2930");
        store.setCountdownVisible("four", false);
        compare(number.text, "66");
        mouseDoubleClickSequence(widget, 50, 50);
        compare(last().name, "ticktick");
    }
    function test_countdown_widget_moves_and_icons_keep_clear() {
        const widget = showCountdowns();
        const before = JSON.stringify(store.positions);
        mousePress(widget, 20, 20);
        for (let i = 1; i <= 12; ++i) mouseMove(widget, 20 - 100, 20);
        verify(widget.dragging);
        mouseMove(desk, 20, 20);
        mouseRelease(desk, 20, 20);
        verify(!widget.dragging);
        wait(30);
        compare(store.countdownPosition, [0, 0]);
        compare(widget.x, 16);
        const rect = {x: widget.x, y: widget.y, w: widget.width, h: widget.height};
        for (const name in desk.cells) {
            const c = desk.cells[name];
            const x = 8 + c.col * desk.cellSize.w, y = 8 + c.row * desk.cellSize.h;
            verify(x >= rect.x + rect.w || y >= rect.y + rect.h, name);
        }
        store.setCountdownEnabled(false);
        wait(30);
        compare(desk.cells["Carpeta"], {col: 0, row: 0});
    }
    function test_countdown_menus() {
        const widget = showCountdowns();
        countdownMenu.clear();
        mouseClick(widget, 40, 40, Qt.RightButton);
        compare(countdownMenu.count, 1);
        const rows = menus.countdownRows();
        const styles = rows[0].children;
        compare(styles.map(row => row.text), ["List", "Single card", "Mosaic", "Rings", "Timeline", "Plain number"]);
        verify(styles[0].checked);
        styles[3].run();
        compare(store.countdownStyle, "rings");
        rows[1].children[0].run();
        compare(store.countdownSize, "small");
        for (let i = 0; i < 3; ++i) menus.countdownRows()[2].children[i].run();
        compare(store.visibleCountdowns.map(item => item.id), ["four"]);
        // The last one cannot be hidden from here.
        verify(!menus.countdownRows()[2].children[3].enabled);
        rows[rows.length - 1].run();
        verify(!store.countdownEnabled);
        const entry = menus.desktopRows(null).find(row => row.text === "Countdowns");
        verify(!entry.children[0].checked);
        entry.children[2].run();
        verify(store.countdownEnabled);
        compare(store.countdownStyle, "list");
    }

    function item(name, kind, extra) {
        return Object.assign({name: name, label: name, dir: kind === "folders", kind: kind, icons: [], writable: true,
                              link: false, broken: false, image: false, thumb: "", uri: "", size: 0, mtime: 0, ctime: 0}, extra || {});
    }
    function center(name) {
        const c = desk.cells[name];
        return {x: 8 + c.col * desk.cellSize.w + desk.cellSize.w / 2, y: 8 + c.row * desk.cellSize.h + 30};
    }
    function init() {
        store.preferences = {positions: {}};
        store.calls = [];
        store.items = [item("Carpeta", "folders"), item("a.png", "pictures"), item("b.png", "pictures"), item("c.txt", "documents"), item("d.zip", "others")];
        desk.clearSelection();
        desk.forceActiveFocus();
        wait(50);
    }
    function last() { return store.calls[store.calls.length - 1]; }

    function test_label_styles_follow_the_preference() {
        const icon = findChild(desk, "desktop-icon-a.png");
        verify(icon);
        const plate = findChild(icon, "label-plate");
        compare(icon.labelStyle, "classic");
        verify(!icon.crisp && !plate.visible);
        store.preferences = {positions: {}, labelStyle: "pill"};
        wait(50);
        verify(icon.crisp && icon.plated && plate.visible);
        verify(icon.lineBoxes.length > 0);
        // Selecting a name swaps the plate for the accent highlight.
        mouseClick(desk, center("a.png").x, center("a.png").y);
        verify(!plate.visible);
        desk.clearSelection();
        store.preferences = {positions: {}, labelStyle: "macos"};
        wait(50);
        verify(icon.crisp && !icon.plated && !plate.visible);
    }
    function test_click_ctrl_click_and_select_all() {
        const a = center("a.png"), b = center("b.png");
        mouseClick(desk, a.x, a.y);
        compare(desk.selectedNames(), ["a.png"]);
        mouseClick(desk, b.x, b.y, Qt.LeftButton, Qt.ControlModifier);
        compare(desk.selectedNames().sort(), ["a.png", "b.png"]);
        keyClick(Qt.Key_A, Qt.ControlModifier);
        compare(desk.selectedNames().length, 5);
        keyClick(Qt.Key_Escape);
        compare(desk.selectedNames().length, 0);
    }
    function test_drag_shows_stack_and_moves_group() {
        const a = center("a.png"), b = center("b.png");
        mouseClick(desk, a.x, a.y);
        mouseClick(desk, b.x, b.y, Qt.LeftButton, Qt.ControlModifier);
        mousePress(desk, a.x, a.y);
        for (let i = 1; i <= 10; ++i) mouseMove(desk, a.x + i * 40, a.y + i * 10);
        verify(desk.dragging);
        const ghost = findChild(desk, "desktop-drag-ghost");
        verify(ghost.visible);
        compare(ghost.count, 2);
        verify(ghost.stacked);
        mouseRelease(desk, a.x + 400, a.y + 100);
        verify(!desk.dragging);
        const target = desk.cells["a.png"];
        const other = desk.cells["b.png"];
        verify(target.col > 2);
        // The pair keeps its vertical arrangement.
        compare(other.col, target.col);
        compare(other.row, target.row + 1);
    }
    function test_drop_on_folder_moves_files() {
        const c = center("c.txt"), folder = center("Carpeta");
        mousePress(desk, c.x, c.y);
        for (let i = 1; i <= 10; ++i) mouseMove(desk, c.x + (folder.x - c.x) * i / 10, c.y + (folder.y - c.y) * i / 10);
        compare(desk.dropFolder, "Carpeta");
        mouseRelease(desk, folder.x, folder.y);
        compare(last().name, "move");
        compare(last().args[0], ["c.txt"]);
        compare(last().args[1], "Carpeta");
    }
    function test_keyboard_actions() {
        const c = center("c.txt");
        mouseClick(desk, c.x, c.y);
        keyClick(Qt.Key_Delete);
        compare(last().name, "trash");
        keyClick(Qt.Key_Return);
        compare(last().name, "open");
        keyClick(Qt.Key_F2);
        compare(desk.renamingName, "c.txt");
        keyClick(Qt.Key_Escape);
        compare(desk.renamingName, "");
    }
    function test_rubber_band() {
        mousePress(desk, 2, 2);
        mouseMove(desk, 60, 60);
        mouseMove(desk, desk.cellSize.w + 40, desk.cellSize.h * 2 + 20);
        verify(desk.banding);
        mouseRelease(desk, desk.cellSize.w + 40, desk.cellSize.h * 2 + 20);
        verify(desk.selectedNames().length >= 2);
    }
    function test_right_click_requests_menu_on_release() {
        let requests = [];
        const handler = (kind, x, y, cell) => requests.push({kind: kind, cell: cell});
        desk.menuRequested.connect(handler);
        mousePress(desk, 900, 600, Qt.RightButton);
        compare(requests.length, 0);
        mouseRelease(desk, 900, 600, Qt.RightButton);
        compare(requests.length, 1);
        compare(requests[0].kind, "desktop");
        verify(requests[0].cell !== null);
        const a = center("a.png");
        mouseClick(desk, a.x, a.y, Qt.RightButton);
        compare(requests[1].kind, "item");
        compare(desk.selectedNames(), ["a.png"]);
        desk.menuRequested.disconnect(handler);
    }
    DesktopMenus { id: menus; store: store; surface: desk }
    SignalSpy { id: settingsAsked; target: store; signalName: "settingsRequested" }
    function test_menu_groups_and_leads_to_settings() {
        const named = (rows, text) => rows.find(row => row.text === text);
        const before = settingsAsked.count;
        verify(!named(menus.desktopRows(null), "Ungroup"));
        named(menus.desktopRows(null), "Group by type").run();
        verify(store.organized);
        verify(!named(menus.desktopRows(null), "Group by type"));
        for (const rows of [menus.desktopRows(null), menus.collectionRows("pictures")])
            named(rows, "Desktop icons…").run();
        compare(settingsAsked.count, before + 2);
        named(menus.collectionRows("pictures"), "Ungroup").run();
        verify(!store.organized);
    }
    function test_organise_only_on_request_and_alt_o() {
        compare(desk.collectionGeometry.rects.length, 0);
        store.organize();
        wait(50);
        compare(desk.collectionGeometry.rects.map(r => r.id), ["documents", "pictures", "folders"]);
        compare(desk.loose.map(i => i.name), ["d.zip"]);
        keyClick(Qt.Key_O, Qt.AltModifier);
        verify(store.collectionsHidden);
        compare(desk.collectionGeometry.rects.length, 0);
        keyClick(Qt.Key_O, Qt.AltModifier);
        verify(!store.collectionsHidden);
    }
}
'''


class DesktopSurfaceTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_surface_gestures(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder in ('core', 'widgets', 'services', 'modules'):
                (root / folder).mkdir()
            shutil.copytree(ROOT / 'modules/desktop', root / 'modules/desktop')
            for name in ('DesktopLayout.js', 'Countdowns.js'):
                shutil.copyfile(ROOT / 'services' / name, root / 'services' / name)
            (root / 'core/qmldir').write_text('singleton Theme 1.0 Theme.qml\nsingleton Appearance 1.0 Appearance.qml\n'
                                              'singleton Language 1.0 Language.qml\nsingleton DesktopStyle 1.0 DesktopStyle.qml\n')
            (root / 'core/Theme.qml').write_text(
                'pragma Singleton\nimport QtQuick\nQtObject {property color background:"black";property color text:"white";'
                'property color muted:"gray";property color accent:"blue";property color ink:"white";readonly property color onAccent:ink;'
                'property color red:"red";property color orange:"orange";property color blue:"blue";property string mode:"dark";'
                'function alpha(c,o){return Qt.rgba(c.r,c.g,c.b,o)}}\n')
            (root / 'core/Appearance.qml').write_text(
                'pragma Singleton\nimport QtQuick\nQtObject {property bool light:false;property color hover:"#222";'
                'property color pressed:"#333";property color hairline:"#444";property color divider:"#444";property color card:"#111";'
                'property color control:"#222";property color panel:"#111";function menuFill(h,l){return l}function menuInk(h,l){return l}}\n')
            (root / 'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property var locale:Qt.locale("en_GB");function tr(es,en){return en}}\n')
            (root / 'core/DesktopStyle.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject {property bool kali:false;property bool deepin:false}\n')
            (root / 'widgets/qmldir').write_text('SurfaceEdge 1.0 SurfaceEdge.qml\n')
            (root / 'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem {property real radius;property real strength}\n')
            (root / 'MockStore.qml').write_text(STORE)
            (root / 'tst_desktop_surface.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-input', str(root / 'tst_desktop_surface.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == '__main__':
    unittest.main()
