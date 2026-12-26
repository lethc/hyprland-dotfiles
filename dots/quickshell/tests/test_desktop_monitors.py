"""Desktop icons and widgets on one monitor or several, with the real preferences service."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
RUNNER = Path(os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'))

# Quickshell's plugins only load inside qs: stand-ins for what the service uses.
MODULES = {
    'Quickshell': {
        '!Quickshell': 'function iconPath(n,c){return ""}',
        'Scope': '',
    },
    'Quickshell/Io': {
        'FileView': 'property string path;property bool blockLoading;property bool printErrors;property string saved:"{}";'
                    'signal loaded();signal loadFailed(var failure);signal saveFailed();'
                    'function text(){return saved}function setText(v){saved=v}',
        'Process': 'property var command:[];property bool running;property bool stdinEnabled;property var stdout;property var stderr;'
                   'signal exited(int code,int status);function write(t){}',
        'SplitParser': 'signal read(string data)',
        'StdioCollector': 'property string text;signal streamFinished()',
        'IpcHandler': 'property string target',
    },
    'Quickshell/Hyprland': {'!Hyprland': 'property var monitors:({values:[{id:0,name:"A"},{id:1,name:"B"}]})'},
    'Quickshell/Wayland': {'!ToplevelManager': 'property var toplevels:({values:[]})'},
}
SINGLETONS = {
    'Theme': 'property color background:"black";property color text:"white";property color muted:"gray";property color accent:"blue";'
             'property color ink:"white";readonly property color onAccent:ink;property color red:"red";property color orange:"orange";property color blue:"blue";property string mode:"dark";'
             'property string iconTheme:"";property var iconMap:({});function themedIcon(n){return n}function alpha(c,o){return Qt.rgba(c.r,c.g,c.b,o)}',
    'Appearance': 'property bool light:false;property string uiFont:"";property color hover:"#222";property color pressed:"#333";property color hairline:"#444";'
                  'property color divider:"#444";property color card:"#111";property color control:"#222";property color panel:"#111"',
    'Language': 'property var locale:Qt.locale("en_GB");property var environment:({});function tr(es,en){return en}function execDetached(c){}',
    'DesktopStyle': 'property bool i3:false;property bool kali:false;property bool deepin:false;property bool skyline:true',
    'Paths': 'property string desktopState:"";function script(n){return n}',
}
TEST = r'''import QtQuick
import QtTest
import "services"
import "modules/desktop"
import "services/DesktopWidgets.js" as Widgets
TestCase {
    id: test
    name: "DesktopMonitors"
    when: windowShown
    visible: true
    width: 1700
    height: 700
    DesktopFilesState {
        id: store
        countdowns: [{id: "x", name: "X", color: "#92D0FF", icon: "", date: "2027-01-01", days: 7, progress: .5}]
    }
    DesktopSurface { id: a; width: 700; height: 500; output: "A"; store: store
        showIcons: store.iconScreens.includes(output); widgets: store.widgetsOn(output) }
    DesktopSurface { id: b; x: 700; width: 1000; height: 700; output: "B"; store: store
        showIcons: store.iconScreens.includes(output); widgets: store.widgetsOn(output) }

    function item(name) {
        return {name: name, label: name, dir: false, kind: "documents", icons: [], writable: true, link: false, broken: false,
                image: false, thumb: "", uri: "", size: 0, mtime: 0, ctime: 0};
    }
    function init() {
        store.preferences = {monitor: "B", positions: {one: [0, 0], two: [0, 1]}};
        store.preferencesReady = true;
        store.items = [item("one"), item("two")];
        store.activeOutput = "";
        wait(30);
    }
    function on() { return [store.iconScreens.join(), store.widgetScreens("countdowns").join()]; }
    function drag(surface, name, col, row) {
        const c = surface.cells[name], w = surface.cellSize.w, h = surface.cellSize.h;
        const x = 8 + c.col * w + w / 2, y = 8 + c.row * h + 30;
        mousePress(surface, x, y);
        for (let i = 1; i <= 8; ++i) mouseMove(surface, x + (col - c.col) * w * i / 8, y + (row - c.row) * h * i / 8);
        mouseRelease(surface, x + (col - c.col) * w, y + (row - c.row) * h);
    }
    function test_general_and_own_monitors() {
        compare(on(), ["B", "B"]);
        compare(store.monitorChoice, "B");
        verify(!findChild(a, "desktop-countdowns").visible && findChild(b, "desktop-countdowns").visible);
        compare(a.loose.length, 0);
        store.setMonitor("*");
        compare(on(), ["A,B", "A,B"]);
        compare(store.monitorChoice, "*");
        verify(findChild(a, "desktop-countdowns").visible && findChild(b, "desktop-countdowns").visible);
        compare(a.loose.length, 2);
        store.setWidgetMonitor("icons", "A");
        compare(on(), ["A", "A,B"]);
        store.setMonitor("B");
        compare(on(), ["A", "B"]);
        store.setWidgetMonitor("countdowns", "*");
        compare(on(), ["A", "A,B"]);
        // A monitor that is not connected: its widget follows the rest.
        store.setWidgetMonitor("icons", "C");
        compare(on(), ["B", "A,B"]);
        store.setWidgetMonitor("icons", "");
        store.setWidgetMonitor("countdowns", "");
        compare(on(), ["B", "B"]);
        compare(store.preferences.widgetMonitors, {});
        // Preferences without any monitor: the first one.
        store.preferences = {};
        compare(on(), ["A", "A"]);
    }
    function test_each_monitor_remembers_its_places() {
        store.setMonitor("*");
        wait(30);
        compare(a.cells.one, {col: 0, row: 0});
        drag(a, "one", 2, 1);
        compare(a.cells.one, {col: 2, row: 1});
        compare(b.cells.one, {col: 0, row: 0});
        drag(b, "two", 5, 3);
        compare(b.cells.two, {col: 5, row: 3});
        compare(a.cells.two, {col: 0, row: 1});
        compare(store.positions.two, [5, 3]);
        // The countdown widget too.
        store.setWidgetPlaces("A", {countdowns: [0, 1]}, ["countdowns"]);
        compare(store.widgetPlaceOn("countdowns", "A"), [0, 1]);
        compare(store.widgetPlaceOn("countdowns", "B"), [1, 0]);
        // One that was never moved goes with it.
        compare(store.widgetPlaceOn("today", "A"), [0, 1]);
        store.setWidgetPlaces("B", {countdowns: [.5, .5]}, ["countdowns"]);
        compare(store.countdown.position, [.5, .5]);
        // Renames, deletions and a new order reach every monitor.
        store.applyRename("one", "uno");
        compare(store.positionsOn("A").uno, [2, 1]);
        compare(store.positionsOn("A").one, undefined);
        store.items = [item("uno")];
        store.ready = true;
        store.pruneLayout();
        compare(Object.keys(store.positionsOn("A")), ["uno"]);
        compare(Object.keys(store.positions), ["uno"]);
        store.setSort("size");
        compare(store.layouts, {A: {countdown: [0, 1]}});
        // Going back to one monitor keeps what was placed on it.
        store.setMonitor("A");
        compare(store.widgetPlaceOn("countdowns", "A"), [0, 1]);
    }
    function test_each_widget_has_its_switch_place_and_order() {
        compare(store.widgetsOn("B"), Widgets.IDS);
        compare(store.widgetsOn("A"), []);
        store.setWidgetMonitor("today", "A");
        compare(store.widgetsOn("A"), ["today"]);
        store.setWidgetEnabled("today", false);
        compare(store.widgetsOn("A"), []);
        verify(!store.widgetWanted("today") && store.widgetWanted("habits"));
        store.setWidgetEnabled("today", true);
        store.setWidgetMonitor("today", "");
        store.setMonitor("*");
        store.setWidgetPlaces("B", {today: [0, 0]}, ["today", "countdowns", "habits"]);
        compare(store.preferences.today.position, [0, 0]);
        compare(store.preferences.widgetOrder.slice(0, 3), ["today", "countdowns", "habits"]);
        compare(store.widgetOrderOn("A"), store.preferences.widgetOrder);
        store.setWidgetPlaces("A", {habits: [.5, 1]}, ["habits", "today", "countdowns"]);
        compare(store.layouts.A.habits, [.5, 1]);
        compare(store.layouts.A.widgetOrder.slice(0, 3), ["habits", "today", "countdowns"]);
        compare(store.layouts.A.widgetOrder.length, Widgets.IDS.length);
        compare(store.widgetOrderOn("B")[0], "today");
        // The size of the countdowns from before is everyone's.
        store.preferences = {countdown: {size: "large"}};
        compare(store.widgetSize, "large");
        store.setWidgetSize("small");
        compare(store.widgetSize, "small");
    }
    function test_new_files_belong_to_the_monitor_in_use() {
        store.setMonitor("*");
        wait(30);
        mouseClick(a, 500, 400);
        verify(a.takesNew && !b.takesNew);
        store.items = store.items.concat([item("new")]);
        store.created("new", true, [3, 2]);
        compare(a.cells.new, {col: 3, row: 2});
        tryCompare(a, "renamingName", "new");
        compare(b.renamingName, "");
        mouseClick(b, 700, 600);
        verify(b.takesNew && !a.takesNew);
        store.setWidgetMonitor("icons", "A");
        verify(a.takesNew && !b.takesNew);
    }
}
'''


class DesktopMonitorTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_widgets_on_several_monitors(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder, types in MODULES.items():
                target = root / 'imports' / folder
                target.mkdir(parents=True, exist_ok=True)
                lines = ['module ' + folder.replace('/', '.')]
                for name, body in types.items():
                    single = name.startswith('!')
                    name = name.lstrip('!')
                    (target / f'{name}.qml').write_text(('pragma Singleton\n' if single else '') + 'import QtQuick\nQtObject{'
                                                        + ('' if single else 'default property list<QtObject> data;') + body + '}')
                    lines.append(f"{'singleton ' if single else ''}{name} 1.0 {name}.qml")
                (target / 'qmldir').write_text('\n'.join(lines) + '\n')
            for folder in ('core', 'widgets', 'services', 'modules'):
                (root / folder).mkdir()
            shutil.copytree(ROOT / 'modules/desktop', root / 'modules/desktop')
            for name in ('DesktopLayout.js', 'Countdowns.js', 'DesktopOutputs.js', 'DesktopWidgets.js', 'DesktopAgenda.js', 'TickTickAgenda.js', 'FocusTimer.js', 'English.js', 'DesktopFilesState.qml'):
                shutil.copyfile(ROOT / 'services' / name, root / 'services' / name)
            for name, body in SINGLETONS.items():
                (root / 'core' / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in SINGLETONS))
            (root / 'widgets/qmldir').write_text('SurfaceEdge 1.0 SurfaceEdge.qml\n')
            (root / 'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem{property real radius;property real strength}')
            (root / 'tst_monitors.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-import', str(root / 'imports'), '-input', str(root / 'tst_monitors.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout[-6000:] + result.stderr[-3000:])


if __name__ == '__main__':
    unittest.main()
