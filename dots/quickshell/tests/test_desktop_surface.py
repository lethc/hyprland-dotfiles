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
import "services/DesktopWidgets.js" as Widgets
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
    readonly property var settings: ({organized: organized, categories: categories, excluded: excluded})
    property var countdowns: []
    property var tasks: null
    property var doneTasks: []
    property var addingTasks: []
    property string taskError: ""
    property var recentTasks: null
    property var scheduledTasks: null
    property string today: "2026-12-25"
    property real minute: new Date(2026, 11, 25, 15, 25).getTime()
    property var focus: null
    property var english: null
    property var patches: ({})
    function updateWidget(id, patch) { patches = {[id]: patch}; }
    property var habits: null
    property bool hasHabits: false
    readonly property string widgetSize: Countdowns.sizeOf(preferences.widgetSize)
    readonly property string countdownStyle: Countdowns.styleOf(options("countdowns").style)
    readonly property var countdownHidden: options("countdowns").hidden || []
    readonly property var visibleCountdowns: countdowns.filter(item => !countdownHidden.includes(item.id))
    function options(id) { return preferences[Widgets.key(id)] || {}; }
    function set(id, patch) { update({[Widgets.key(id)]: Object.assign({}, options(id), patch)}); }
    function widgetEnabled(id) { return options(id).enabled !== false; }
    function setWidgetEnabled(id, v) { set(id, {enabled: v}); }
    function widgetPlaceOn(id, output) { return Countdowns.positionOf(options(id).position ?? options("countdowns").position); }
    function widgetOrderOn(output) { return Widgets.orderOf(preferences.widgetOrder); }
    function setWidgetPlaces(output, places, order) {
        for (const id in places) set(id, {position: places[id]});
        update({widgetOrder: order});
    }
    function setWidgetSize(v) { update({widgetSize: v}); }
    function setCountdownStyle(v) { set("countdowns", {enabled: true, style: v}); }
    function setCountdownVisible(id, v) { set("countdowns", {hidden: countdownHidden.filter(o => o !== id).concat(v ? [] : [id])}); }
    function openTickTick() { log("ticktick", []); }
    signal widgetRefreshRequested(string id)
    signal calendarRequested()
    signal taskCompleted(var task)
    signal taskAdded(string title)
    signal taskReturned(string title)
    signal habitChecked(var habit)
    signal widgetOptionsRequested(string id)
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
import "services/DesktopWidgets.js" as Widgets
import "services/English.js" as English
TestCase {
    id: test
    name: "DesktopSurface"
    when: windowShown
    visible: true
    width: 1200
    height: 700
    MockStore { id: store }
    DesktopSurface { id: desk; anchors.fill: parent; store: store; focus: true; widgets: Widgets.IDS.filter(id => store.widgetEnabled(id)) }
    SignalSpy { id: widgetMenu; target: desk; signalName: "widgetMenuRequested" }
    SignalSpy { id: completed; target: store; signalName: "taskCompleted" }
    SignalSpy { id: added; target: store; signalName: "taskAdded" }
    SignalSpy { id: checked; target: store; signalName: "habitChecked" }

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
        store.setWidgetSize("large");
        wait(30);
        compare(widget.width, 230);
        store.setWidgetEnabled("countdowns", false);
        verify(!widget.visible);
        store.setWidgetEnabled("countdowns", true);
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
        compare(store.widgetPlaceOn("countdowns"), [0, 0]);
        tryCompare(widget, "x", 16);
        tryCompare(widget, "y", 16);
        const rect = {x: widget.x, y: widget.y, w: widget.width, h: widget.height};
        for (const name in desk.cells) {
            const c = desk.cells[name];
            const x = 8 + c.col * desk.cellSize.w, y = 8 + c.row * desk.cellSize.h;
            verify(x >= rect.x + rect.w || y >= rect.y + rect.h, name);
        }
        store.setWidgetEnabled("countdowns", false);
        wait(30);
        compare(desk.cells["Carpeta"], {col: 0, row: 0});
    }
    function test_countdown_menus() {
        const widget = showCountdowns();
        widgetMenu.clear();
        mouseClick(widget, 40, 40, Qt.RightButton);
        compare(widgetMenu.count, 1);
        compare(widgetMenu.signalArguments[0][0], "countdowns");
        const rows = menus.widgetRows("countdowns");
        const styles = rows[0].children;
        compare(styles.map(row => row.text), ["List", "Single card", "Mosaic", "Rings", "Timeline", "Plain number"]);
        verify(styles[0].checked);
        styles[3].run();
        compare(store.countdownStyle, "rings");
        rows[2].children[0].run();
        compare(store.widgetSize, "small");
        for (let i = 0; i < 3; ++i) menus.widgetRows("countdowns")[1].children[i].run();
        compare(store.visibleCountdowns.map(item => item.id), ["four"]);
        // The last one cannot be hidden from here.
        verify(!menus.widgetRows("countdowns")[1].children[3].enabled);
        rows[rows.length - 1].run();
        verify(!store.widgetEnabled("countdowns"));
        const entries = menus.desktopRows(null).find(row => row.text === "Widgets").children;
        compare(entries.map(row => row.text), ["Countdowns", "Now", "Today", "Habits", "Week", "Progress", "Focus", "Vocabulary"]);
        verify(!entries[0].checked && entries[1].checked);
        entries[0].run();
        verify(store.widgetEnabled("countdowns"));
        entries[3].run();
        verify(!store.widgetEnabled("habits"));
    }
    function task(id, change) { return Object.assign({id: id, projectId: "p", title: id, priority: 0, allDay: true, time: "", date: "2026-12-25", overdue: false}, change); }
    function habit(id, change) { return Object.assign({id: id, name: id, icon: "", color: "", numeric: false, goal: 1, step: 1, unit: "Count", value: 0, streak: 0, done: false}, change); }
    function showAll() {
        store.tasks = [task("late", {overdue: true, date: "2026-12-21"}), task("call", {allDay: false, time: "10:30", priority: 5}), task("shop")];
        store.doneTasks = [task("mail")];
        store.habits = [habit("water", {numeric: true, goal: 8, value: 5}), habit("read", {done: true, value: 1})];
        store.hasHabits = true;
        const widget = showCountdowns();
        completed.clear(); added.clear(); checked.clear();
        return [widget, findChild(desk, "desktop-today"), findChild(desk, "desktop-habits")];
    }
    function cleanup() {
        desk.takeFocus();
        const moved = desk.widgetRests.length > 0 || findChild(desk, "desktop-widgets").sliding;
        store.tasks = null; store.doneTasks = []; store.addingTasks = []; store.taskError = "";
        store.habits = null; store.hasHabits = false; store.scheduledTasks = null; store.recentTasks = null; store.focus = null; store.english = null; store.countdowns = [];
        // The icons go back to the cells the widgets leave.
        if (moved) wait(420);
    }
    QtObject {
        id: timer
        property var timer: ({round: 2})
        property var lengths: ({rounds: 4})
        property string phase: "idle"
        property bool active: phase !== "idle"
        property bool paused: false
        property var task: null
        property string digits: "25:00"
        property real share: 1
        property int seconds: 3000
        property var calls: []
        function log(name) { calls = calls.concat([name]); }
        function toggle() { log("toggle"); } function skip() { log("skip"); } function stop() { log("stop"); }
        function begin(task) { log("begin " + task.id); } function choose(task) { log("choose " + (task ? task.id : "none")); }
    }
    function test_now_week_and_progress() {
        store.scheduledTasks = [task("bank", {allDay: false, time: "16:00", until: "16:30", startsAt: new Date(2026, 11, 25, 16).getTime(), projectName: "Home"}),
            task("dinner", {date: "2026-12-26", endDate: "2026-12-26"}), task("rent", {date: "2027-01-02", endDate: "2027-01-02"})];
        store.recentTasks = [task("x"), task("y"), task("z", {date: "2026-12-22"})];
        wait(30);
        const now = findChild(desk, "desktop-now"), week = findChild(desk, "desktop-week"), progress = findChild(desk, "desktop-progress");
        verify(now.visible && week.visible && progress.visible);
        compare(findChild(now, "now-headline").text, "In 35 min");
        compare(findChild(now, "now-after").text, "dinner");
        const tall = now.height;
        store.minute += 3600000 * 3;
        tryVerify(() => now.height < tall);
        store.minute -= 3600000 * 3;
        // en_GB weeks start on Monday, so today is the fifth.
        compare(findChild(week, "widget-count").text, "2 tasks");
        compare(week.entries.map(e => e.task.id), ["bank", "dinner", "rent"]);
        const y = 60, x = n => 10 + (week.width - 20) / 7 * (n + .5);
        mouseClick(week, x(5), y);
        compare(week.entries.map(e => e.task.id), ["dinner"]);
        mouseClick(week, x(6), y);
        verify(findChild(week, "week-empty").visible);
        mouseClick(week, x(6), y);
        compare(week.entries.length, 3);
        mouseWheel(week, 100, 15, 0, -120);
        compare(week.offset, 1);
        compare(findChild(week, "widget-count").text, "1 task");
        mouseWheel(week, 100, 15, 0, 120);
        compare(findChild(progress, "widget-count").text, "2 today · 3 in 7 days");
        const bars = findChildren(progress, "progress-bar");
        compare(bars.length, 7);
        verify(bars[6].height > bars[3].height && bars[3].height > bars[0].height);
    }
    function findChildren(item, name) {
        let found = [];
        for (const child of item.children) {
            if (child.objectName === name) found.push(child);
            found = found.concat(findChildren(child, name));
        }
        return found;
    }
    QtObject {
        id: english
        property string look: "card"
        property string group: "all"
        property bool mixed: true
        property var lists: []
        readonly property string list: lists.find(l => l.chosen)?.name ?? ""
        property var words: English.parse("## Words\nwobbly (/w/) = tambaleante, e.g. A bit wobbly.\nhint (/h/) = pista, e.g. Give me a hint.\nswamp = pantano, e.g. In that swamp.")
        property var word: words[0]
        property string face: "browse"
        property bool alone: false
        property var known: words
        property bool gapable: true
        property var daily: words
        property int open: 0
        property var review: ({counts: {total: 9, seen: 4, learnt: 1, learning: 1, due: 2, new: 1, today: 3}, wake: null,
            choices: [{rating: 1, minutes: 5, days: 0}, {rating: 2, minutes: 10, days: 0}, {rating: 3, minutes: 0, days: 2}, {rating: 4, minutes: 0, days: 91}]})
        property string reviewError: ""
        property real asked: 0
        property bool revealed: false
        property var calls: []
        function log(name) { calls = calls.concat([name]); }
        function turn(steps) { log("turn " + steps); } function mark(rating) { log("mark " + rating); }
        function undo() { log("undo"); } function more() { log("more"); }
        function markRead() { log("read"); } function choose(what) { log("choose " + what); }
        function renew() { log("renew"); } function openFile() { log("file"); }
    }
    function test_english_styles() {
        english.calls = [];
        store.english = english;
        wait(30);
        const widget = findChild(desk, "desktop-english"), part = name => findChild(widget, "english-" + name);
        const inside = item => {
            const from = item.mapToItem(widget, 0, 0), to = item.mapToItem(widget, item.width, item.height);
            return from.x > 7 && from.y > 4 && to.x < widget.width - 7 && to.y < widget.height - 6;
        };
        verify(widget.visible);
        const height = widget.height;
        // Looking through the known ones, with something pending.
        compare([part("word").text, part("ipa").text, part("meaning").text], ["wobbly", "/w/", "tambaleante"]);
        verify(!part("read").visible && !part("reveal").visible && !part("wake").visible);
        mouseClick(part("next"));
        mouseClick(part("previous"));
        mouseWheel(widget, 100, 60, 0, -120);
        mouseDoubleClickSequence(widget, 100, 140);
        compare(part("back").caption, "Back to the review");
        mouseClick(part("back"));
        english.known = english.words.slice(0, 1);
        verify(!part("next").visible && !part("previous").visible && part("back").visible);
        english.known = english.words;
        for (const id of ["card", "recall", "gap"]) {
            verify(inside(part("tab-" + id)));
            mouseClick(part("tab-" + id));
        }
        compare(english.calls, ["turn 1", "turn -1", "turn 1", "file", "choose ", "choose card", "choose recall", "choose gap"]);
        verify(menus.widgetRows("english").some(row => row.text === "Another word"));
        verify(menus.widgetRows("english").some(row => row.text === "Undo the last answer"));

        english.calls = [];
        english.face = "read";
        compare(part("title").text, "New word");
        verify(part("tab-card").primary && part("meaning").visible && !part("next").visible && inside(part("read")));
        mouseClick(part("read"));
        verify(!menus.widgetRows("english").some(row => row.text === "Another word"));

        english.face = "recall";
        verify(part("tab-recall").primary && part("title").text === "4 left");
        verify(part("word").visible && !part("meaning").visible && !part("read").visible);
        mouseClick(part("reveal"));
        verify(part("meaning").visible && !part("reveal").visible);
        const answers = [1, 2, 3, 4].map(rating => part("answer-" + rating));
        compare(answers.map(answer => answer.detail), ["5 min", "10 min", "2d", "3 mo"]);
        verify(answers.every(inside));
        answers.forEach(answer => mouseClick(answer));
        compare(english.calls, ["read", "mark 1", "mark 2", "mark 3", "mark 4"]);

        english.revealed = false;
        english.face = "gap";
        verify(part("tab-gap").primary && !part("word").visible && part("meaning").visible);
        verify(part("sentence").text.includes("______") && !part("answer").visible);
        mouseClick(part("reveal"));
        verify(part("sentence").text.includes("wobbly") && part("answer").visible && answers[0].visible);

        // Everything done, and then something wrong.
        english.calls = [];
        english.word = null;
        english.face = "done";
        english.gapable = false;
        english.review = Object.assign({}, english.review, {counts: {total: 9, seen: 4, learnt: 1, learning: 0, due: 0, new: 0, today: 3}});
        compare([part("title").text, part("done").text], ["All done", "All done"]);
        verify(widget.visible && !part("word").visible && !answers[0].visible && !part("sentence").visible && !part("tab-gap").enabled);
        mouseClick(part("tab-gap"));
        mouseClick(part("more"));
        compare(english.calls, ["more"]);
        english.review = null;
        english.alone = true;
        english.reviewError = "Falta algo";
        compare(part("done").text, "Falta algo");
        verify(widget.visible && !part("more").visible);
        english.word = english.words[0];
        english.face = "browse";
        verify(part("word").visible && !part("back").visible && !part("wake").visible);
        compare(widget.height, height);

        english.look = "list";
        wait(30);
        const tall = widget.height;
        mouseClick(widget, 100, 38 + 83 + 14);
        compare(english.open, 1);
        compare(widget.height, tall);
        const rows = findChildren(widget, "english-row");
        verify(rows[1].opened && !rows[0].opened);
        // A drag that starts on a row takes the widget.
        mousePress(widget, 100, 38 + 14);
        mouseMove(widget, 100, 38 + 40);
        mouseMove(widget, 100, 38 + 60);
        verify(widget.dragging);
        mouseRelease(widget, 100, 38 + 20);

        english.look = "compact";
        wait(30);
        verify(widget.height < 90);
        const menu = menus.widgetRows("english");
        compare(menu.slice(0, 2).map(row => row.children.length), [3, 3]);
        verify(menu[0].children[1].checked);
        menu[0].children[2].run();
        compare(store.patches, {english: {style: "list"}});
        menu.find(row => row.text === "Another word").run();
        menu.find(row => row.text === "Open the notes").run();
        compare(english.calls.slice(-2), ["renew", "file"]);
        verify(!menu.some(row => row.text === "Open TickTick"));
        english.words = [];
        verify(!widget.visible);
    }
    function test_choosing_the_language() {
        const words = English.parse("## Palabras\npusilánime (/pu.siˈla.ni.me/) = adj. Dicho de una persona: Falta de ánimo y valor para tomar decisiones o afrontar situaciones comprometidas, e.g. Fue tan pusilánime que no se atrevió a defender a su amigo.\nescampar (/es.kamˈpaɾ/) = dejar de llover, e.g. Va a escampar.");
        const before = {words: english.words, word: english.word, review: english.review, face: english.face, look: english.look, alone: english.alone, reviewError: english.reviewError};
        english.words = words;
        english.word = words[0];
        english.alone = false;
        english.reviewError = "";
        english.review = {counts: {total: 9, seen: 4, learnt: 1, learning: 0, due: 0, new: 3, today: 0}, wake: null, choices: [{rating: 3, minutes: 0, days: 2}]};
        english.face = "browse";
        english.look = "card";
        store.english = english;
        wait(30);
        const widget = findChild(desk, "desktop-english"), part = name => findChild(widget, "english-" + name);
        // With only one there is nothing to choose.
        verify(widget.visible && !part("picker").visible);
        compare(part("title").x, 16);
        verify(!menus.widgetRows("english").some(row => row.text === "Language"));
        english.lists = [{name: "Inglés", file: "~/En.md", chosen: false, left: 5}, {name: "Español", file: "~/Es.md", chosen: true, left: 3}];
        wait(30);
        const clear = () => {
            const title = part("title"), picker = part("picker"), end = title.x + Math.min(title.width, title.implicitWidth);
            return picker.visible && title.x > picker.x + picker.width && title.implicitWidth <= title.width + 1 && end < widget.width - 80;
        };
        verify(clear() && part("others").visible);
        compare(part("picker").Accessible.name, "Language: Español");
        // A long definition is whole, and nothing goes over the buttons.
        const meaning = part("meaning");
        for (const [face, shown] of [["browse", false], ["recall", true], ["gap", false], ["gap", true]]) {
            english.face = face;
            english.revealed = shown;
            wait(30);
            verify(clear(), face);
            const sentence = part("sentence");
            verify(face !== "gap" || sentence.y + sentence.contentHeight <= meaning.y + 1, "sentence " + sentence.contentHeight);
            verify(!meaning.truncated || face === "gap", face);
            verify(meaning.y + meaning.contentHeight < (face === "gap" ? 113 : 147), face + " " + meaning.contentHeight);
        }
        english.revealed = false;
        let asked = null;
        const heard = (id, x, y) => asked = [id, x, y];
        desk.widgetMenuRequested.connect(heard);
        for (const [look, name] of [["card", "picker"], ["list", "picker"], ["compact", "lists"]]) {
            english.look = look;
            wait(30);
            asked = null;
            const item = part(name), p = item.mapToItem(desk, 0, item.height);
            mouseClick(item);
            compare(asked[0], "english-lists", look);
            verify(Math.abs(asked[1] - p.x) < 2 && asked[2] >= p.y && asked[2] < p.y + 6, look);
        }
        desk.widgetMenuRequested.disconnect(heard);
        store.patches = {};
        const rows = menus.widgetRows("english-lists");
        compare(rows.map(row => [row.text, row.checked, row.shortcut]), [["Inglés", false, "5"], ["Español", true, "3"]]);
        rows[0].run();
        compare(store.patches, {english: {file: "~/En.md"}});
        english.mixed = false;
        const menu = menus.widgetRows("english");
        compare([menu[0].text, menu[0].children.length], ["Language", 2]);
        verify(!menu.some(row => row.text === "What to show"));
        english.mixed = true;
        english.lists = [];
        Object.assign(english, before);
    }
    function test_focus_buttons_and_task() {
        timer.calls = [];
        store.focus = timer;
        store.tasks = [task("a"), task("b")];
        wait(30);
        const focus = findChild(desk, "desktop-focus"), today = findChild(desk, "desktop-today");
        verify(focus.visible);
        compare(findChild(focus, "focus-digits").text, "25:00");
        compare(findChild(focus, "focus-round").text, "Session 2 of 4");
        compare(findChild(focus, "focus-total").text, "Today 50 min");
        verify(!findChild(focus, "focus-skip").visible);
        mouseClick(findChild(focus, "focus-toggle"));
        timer.phase = "work";
        wait(30);
        mouseClick(findChild(focus, "focus-skip"));
        mouseClick(findChild(focus, "focus-stop"));
        compare(timer.calls, ["toggle", "skip", "stop"]);
        // The name opens the menu, which has today's tasks.
        widgetMenu.clear();
        mouseClick(findChild(focus, "focus-task"));
        compare(widgetMenu.signalArguments[0][0], "focus");
        const rows = menus.widgetRows("focus");
        compare(rows.slice(0, 3).map(row => row.text), ["Pause", "Stop", "Task"]);
        compare(rows[2].children.map(row => row.text), ["None", "a", "b"]);
        rows[2].children[2].run();
        // And a task of Today has its button while the pointer is on it.
        mouseMove(today, 100, 38 + today.rowHeight / 2);
        const button = findChild(today, "today-focus");
        tryVerify(() => button.visible);
        mouseClick(button);
        compare(timer.calls.slice(3), ["choose b", "begin a"]);
        compare(completed.count, 0);
        store.setWidgetEnabled("focus", false);
        verify(!button.visible && !focus.visible);
        timer.phase = "idle";
    }
    function test_widgets_stack_up_in_a_column() {
        const [counts, today, habits] = showAll();
        verify(counts.visible && today.visible && habits.visible);
        compare(today.x, counts.x);
        compare(today.y, counts.y + counts.height + 12);
        compare(habits.y, today.y + today.height + 12);
        compare(desk.widgetRests.length, 3);
        store.setWidgetEnabled("countdowns", false);
        tryCompare(today, "y", 16);
        store.setWidgetEnabled("countdowns", true);
        // Not read yet: not there.
        store.tasks = null;
        verify(!today.visible);
    }
    function test_dragging_changes_the_order() {
        const [counts, today, habits] = showAll();
        const heights = [counts.height, today.height];
        mousePress(today, 80, 15);
        for (let i = 1; i <= 8; ++i) mouseMove(desk, today.x + 80, 230 - i * 25);
        verify(today.dragging);
        // The countdowns already make room for it.
        tryCompare(counts, "y", 16 + heights[1] + 12);
        mouseRelease(desk, today.x + 80, 30);
        compare(store.widgetOrderOn("").filter(id => desk.widgets.includes(id) && ["today", "countdowns", "habits"].includes(id)), ["today", "countdowns", "habits"]);
        tryCompare(today, "y", 16);
        compare(store.widgetPlaceOn("today"), [1, 0]);
        // Alone on the other side; the rest stay.
        mousePress(today, 80, 15);
        for (let i = 1; i <= 8; ++i) mouseMove(desk, 700 - i * 80, 200);
        mouseRelease(desk, 60, 200);
        verify(!today.dragging);
        tryVerify(() => today.x === 16 || today.x < 20);
        tryCompare(counts, "y", 16);
        compare(counts.x + counts.width, desk.width - 16);
    }
    function test_today_lists_completes_and_adds() {
        const today = showAll()[1];
        const count = findChild(today, "widget-count");
        compare(count.text, "1 of 4");
        compare(today.entries.map(entry => entry.task.title + ":" + entry.state), ["late:open", "call:open", "shop:open", "mail:done"]);
        const rows = today.rowHeight, head = 38;
        mouseClick(today, 25, head + rows * 1.5);
        compare(completed.count, 1);
        compare(completed.signalArguments[0][0].id, "call");
        // The finished one and the text do nothing.
        mouseClick(today, 25, head + rows * 3.5);
        mouseClick(today, 100, head + rows * .5);
        compare(completed.count, 1);
        // Adding, with keys that are not for the icons.
        const field = findChild(today, "today-add");
        store.calls = [];
        mouseClick(field);
        verify(field.activeFocus && desk.typing);
        mouseClick(desk, 500, 600);
        verify(!desk.typing);
        mouseClick(field);
        keyClick("a"); keyClick("b"); keyClick(Qt.Key_F5); keyClick(Qt.Key_Delete); keyClick(Qt.Key_Down);
        compare(store.calls.length, 0);
        keyClick(Qt.Key_Return);
        compare(added.count, 1);
        compare(added.signalArguments[0][0], "ab");
        compare(field.text, "");
        keyClick(Qt.Key_Return);
        compare(added.count, 1);
        store.addingTasks = ["ab"];
        compare(count.text, "1 of 5");
        // TickTick refused it: the text comes back.
        store.addingTasks = [];
        store.activeOutput = desk.output;
        store.taskReturned("ab");
        compare(field.text, "ab");
        keyClick(Qt.Key_Escape);
        compare(field.text, "");
        verify(!desk.typing);
        store.tasks = [];
        store.doneTasks = [];
        verify(findChild(today, "today-empty").visible);
    }
    function test_long_lists_shorten_and_turn_with_the_wheel() {
        const [counts, today, habits] = showAll();
        store.tasks = Array.from({length: 12}, (_, i) => task("t" + i));
        store.doneTasks = [];
        store.habits = ["a", "b", "c", "d"].map(id => habit(id));
        wait(30);
        verify(today.rows < 7 && today.rows >= 3);
        for (const rect of desk.widgetRests) verify(rect.y + rect.h <= desk.height - 15);
        const count = findChild(today, "widget-count");
        compare(count.text, "0 of 12 · " + (12 - today.rows) + " more");
        mouseWheel(today, 100, 60, 0, -240);
        compare(today.start, 2);
        for (let i = 0; i < 10; ++i) mouseWheel(today, 100, 60, 0, -240);
        compare(today.start, 12 - today.rows);
    }
    function test_habits_show_progress_and_check_in() {
        const habits = showAll()[2];
        compare(findChild(habits, "widget-count").text, "1 of 2");
        mouseClick(habits, habits.width - 30, 38 + habits.rowHeight / 2);
        compare(checked.count, 1);
        compare(checked.signalArguments[0][0].id, "water");
        store.habits = [];
        const empty = findChild(habits, "habits-empty");
        verify(empty.visible && empty.text.startsWith("None"));
        store.hasHabits = false;
        verify(empty.text.startsWith("No habits yet"));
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
            named(rows, "Desktop options…").run();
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
            for name in ('DesktopLayout.js', 'Countdowns.js', 'DesktopWidgets.js', 'DesktopAgenda.js', 'TickTickAgenda.js', 'FocusTimer.js', 'English.js'):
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
                'property color control:"#222";property color panel:"#111";property string uiFont:"";function menuFill(h,l){return l}function menuInk(h,l){return l}}\n')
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
