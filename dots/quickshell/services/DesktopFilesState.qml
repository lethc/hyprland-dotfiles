pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../core"
import "DesktopLayout.js" as Layout
import "Countdowns.js" as Countdowns
import "DesktopOutputs.js" as Outputs
import "DesktopWidgets.js" as Widgets

// One desktop-folder worker and one preferences file shared by every monitor.
Scope {
    id: store

    property var items: []
    property string directory: ""
    property var templates: []
    property bool ready: false
    property bool preferencesReady: false
    property string error: ""
    property bool clipboardHasFiles: false
    property bool clipboardHasImage: false
    property var cutNames: []
    property var preferences: ({})
    property int revision: 0

    signal created(string name, bool rename, var cell)
    signal renamed(string from, string to)
    signal pasted(var names, var cell)
    signal settingsRequested()
    signal wallpaperRequested()
    signal widgetRefreshRequested(string id)
    // The options of a widget, in Settings.
    signal widgetOptionsRequested(string id)
    signal calendarRequested()
    signal taskCompleted(var task)
    signal taskAdded(string title)
    // TickTick did not take it: the text goes back to its field.
    signal taskReturned(string title)
    signal habitChecked(var habit)

    // The whole desktop (icons and the right-click menu over the wallpaper).
    readonly property bool enabled: preferences.enabled !== false
    readonly property bool autoArrange: preferences.autoArrange === true
    readonly property int iconSizeIndex: Number.isInteger(preferences.iconSize) ? Math.max(0, Math.min(4, preferences.iconSize)) : 1
    // Nothing is grouped until requested.
    readonly property bool organized: preferences.organized === true
    readonly property var categories: Object.assign({}, Layout.DEFAULT_CATEGORIES, preferences.categories || {})
    readonly property bool hideShortcut: preferences.hideShortcut !== false
    // How the names read over the wallpaper: macOS-style with a plate behind them (the default
    // in Skyline, whose glass panels it matches), macOS-style alone, or Deepin's soft shadow.
    readonly property string labelStyle: ["pill", "macos", "classic"].includes(preferences.labelStyle) ? preferences.labelStyle : DesktopStyle.skyline ? "pill" : "classic"
    readonly property bool collectionsHidden: organized && preferences.collectionsHidden === true
    readonly property var collapsed: preferences.collapsed || ({})
    readonly property string sort: ["name", "mtime", "ctime", "size", "type"].includes(preferences.sort) ? preferences.sort : "name"
    readonly property var positions: preferences.positions || ({})
    readonly property var order: Array.isArray(preferences.order) ? preferences.order : []
    readonly property var excluded: Array.isArray(preferences.excluded) ? preferences.excluded : []
    readonly property string monitorPreference: typeof preferences.monitor === "string" ? preferences.monitor : ""
    readonly property var monitorNames: Hyprland.monitors.values.slice().sort((a, b) => a.id - b.id).map(m => m.name)
    // The widgets are shown on one monitor (the chosen one, else Hyprland's
    // first) or on all of them, and each widget may have a choice of its own.
    readonly property bool allMonitors: preferences.allMonitors === true
    readonly property string monitorChoice: allMonitors ? Outputs.ALL : Outputs.general(monitorPreference, monitorNames)
    readonly property var widgetMonitors: preferences.widgetMonitors && typeof preferences.widgetMonitors === "object" ? preferences.widgetMonitors : ({})
    readonly property string iconScreen: Outputs.main(widgetMonitor("icons"), monitorPreference, monitorNames)
    readonly property var iconScreens: Outputs.shown(widgetMonitor("icons"), monitorPreference, allMonitors, monitorNames)
    function widgetScreens(id) { return Outputs.shown(widgetMonitor(id), monitorPreference, allMonitors, monitorNames); }
    // The monitor of the last press on the desktop: new files appear there.
    property string activeOutput: ""
    function widgetMonitor(id) { return typeof widgetMonitors[id] === "string" ? widgetMonitors[id] : ""; }
    function placesNewFiles(output) {
        return output === (iconScreens.includes(activeOutput) ? activeOutput : iconScreen);
    }

    // Every monitor remembers its own places once something is moved there;
    // until then it shows the shared ones, which the main monitor writes.
    readonly property var layouts: preferences.layouts && typeof preferences.layouts === "object" ? preferences.layouts : ({})
    function positionsOn(output) { return Outputs.own(layouts, output, "positions") ?? positions; }
    function orderOn(output) { return Outputs.own(layouts, output, "order") ?? order; }
    function ownsIcons(output) { return output === iconScreen || Outputs.own(layouts, output, "positions") !== undefined; }
    readonly property var settings: ({
            organized: organized,
            categories: categories,
            excluded: excluded
        })

    // -------------------------------------------------------------- widgets
    // The widgets over the wallpaper (Widgets.IDS). Each one keeps
    // its options under Widgets.key(id): {enabled, position, ...}.
    function widgetOptions(id) {
        const value = preferences[Widgets.key(id)];
        return value && typeof value === "object" ? value : {};
    }
    function widgetEnabled(id) { return widgetOptions(id).enabled !== false; }
    function setWidgetEnabled(id, value) { updateWidget(id, {enabled: !!value}); }
    function updateWidget(id, patch) { update({[Widgets.key(id)]: Object.assign({}, widgetOptions(id), patch)}); }
    // Whether some monitor needs its data.
    function widgetWanted(id) { return preferencesReady && enabled && widgetEnabled(id); }
    function widgetsOn(output) { return Widgets.IDS.filter(id => widgetEnabled(id) && widgetScreens(id).includes(output)); }
    // One that was never moved goes with the countdowns, in their column.
    function widgetPlaceOn(id, output) {
        return Countdowns.positionOf(Outputs.own(layouts, output, Widgets.key(id)) ?? widgetOptions(id).position
            ?? Outputs.own(layouts, output, "countdown") ?? countdown.position);
    }
    function widgetOrderOn(output) { return Widgets.orderOf(Outputs.own(layouts, output, "widgetOrder") ?? preferences.widgetOrder); }
    // places: {id: [x, y]}. Each widget's main monitor writes the shared place.
    function setWidgetPlaces(output, places, order) {
        const patch = {}, own = {};
        for (const id in places) {
            const key = Widgets.key(id), place = Countdowns.positionOf(places[id]);
            if (output === Outputs.main(widgetMonitor(id), monitorPreference, monitorNames) && Outputs.own(layouts, output, key) === undefined)
                patch[key] = Object.assign({}, widgetOptions(id), {position: place});
            else
                own[key] = place;
        }
        const next = Widgets.orderOf(order);
        if (next.join() !== widgetOrderOn(output).join()) {
            if (output === Outputs.general(monitorPreference, monitorNames) && Outputs.own(layouts, output, "widgetOrder") === undefined)
                patch.widgetOrder = next;
            else
                own.widgetOrder = next;
        }
        if (Object.keys(own).length)
            patch.layouts = Outputs.withOwn(layouts, output, own);
        update(patch);
    }
    // Shared by all of them, so that a column has one width.
    readonly property string widgetSize: Countdowns.sizeOf(preferences.widgetSize ?? countdown.size)
    function setWidgetSize(value) { update({widgetSize: Countdowns.sizeOf(value)}); }
    // Why a widget has nothing to show, for Settings: {id: text}.
    property var widgetMessages: ({})
    property var countdowns: []
    // Today's open tasks (null until read), the finished ones and the titles of
    // the ones being added.
    property var tasks: null
    property var doneTasks: []
    // The finished ones of the last seven days (null until read), every open
    // task with a date, the current day and the time to the minute.
    property var recentTasks: null
    property var scheduledTasks: null
    property string today: ""
    property real minute: 0
    // The focus timer (FocusState).
    property var focus: null
    // The words of the vocabulary widget (EnglishState).
    property var english: null
    property var addingTasks: []
    property string taskError: ""
    // Today's habits (null until read) and whether there are any at all.
    property var habits: null
    property bool hasHabits: false

    readonly property var countdown: widgetOptions("countdowns")
    readonly property bool countdownEnabled: widgetEnabled("countdowns")
    readonly property string countdownStyle: Countdowns.styleOf(countdown.style)
    readonly property var countdownHidden: Array.isArray(countdown.hidden) ? countdown.hidden : []
    readonly property var visibleCountdowns: countdowns.filter(item => !countdownHidden.includes(item.id))

    // ------------------------------------------------------------ preferences
    function update(patch) {
        if (!preferencesReady)
            return;
        preferences = Object.assign({}, preferences, patch, {version: 1});
        saveTimer.restart();
    }
    function setEnabled(value) { update({enabled: !!value}); }
    function setAutoArrange(value) { update({autoArrange: !!value}); }
    function setIconSize(index) { update({iconSize: Math.max(0, Math.min(4, Math.round(index)))}); }
    function setCategory(id, value) {
        if (!Layout.CATEGORIES.includes(id))
            return;
        const next = Object.assign({}, categories);
        next[id] = !!value;
        update({categories: next});
    }
    function setHideShortcut(value) { update({hideShortcut: !!value}); }
    function setLabelStyle(value) { update({labelStyle: ["pill", "macos", "classic"].includes(value) ? value : "classic"}); }
    // Choosing a style also shows the widget.
    function setCountdownStyle(value) { updateWidget("countdowns", {enabled: true, style: Countdowns.styleOf(value)}); }
    function setCountdownVisible(id, value) {
        updateWidget("countdowns", {hidden: countdownHidden.filter(other => other !== id).concat(value ? [] : [id])});
    }
    // The monitor stays saved under "all": it keeps the shared places.
    function setMonitor(name) { update(name === Outputs.ALL ? {monitor: Outputs.general(monitorPreference, monitorNames), allMonitors: true} : {monitor: name, allMonitors: false}); }
    function setWidgetMonitor(id, name) {
        const next = Object.assign({}, widgetMonitors);
        if (name)
            next[id] = name;
        else
            delete next[id];
        update({widgetMonitors: next});
    }
    function setSort(value) {
        // A new sort order rearranges every icon, as on other desktops.
        update({sort: value, positions: {}, order: [], layouts: Outputs.mapLayouts(layouts, entry => {
            delete entry.positions;
            delete entry.order;
            return entry;
        })});
    }
    function organize() { update({organized: true, excluded: [], collectionsHidden: false}); }
    function ungroup() { update({organized: false, excluded: [], collectionsHidden: false}); }
    function toggleCollections() {
        if (organized && hideShortcut)
            update({collectionsHidden: !collectionsHidden});
    }
    function toggleCollapsed(id) {
        const next = Object.assign({}, collapsed);
        next[id] = !next[id];
        update({collapsed: next});
    }
    function setLayout(positionsValue, orderValue, excludedValue, output) {
        const places = {};
        if (positionsValue !== undefined) places.positions = positionsValue;
        if (orderValue !== undefined) places.order = orderValue;
        const shared = !output || output === iconScreen && Outputs.own(layouts, output, "positions") === undefined && Outputs.own(layouts, output, "order") === undefined;
        const patch = shared || !Object.keys(places).length ? places : {layouts: Outputs.withOwn(layouts, output, places)};
        if (excludedValue !== undefined) patch.excluded = excludedValue;
        update(patch);
    }

    // ------------------------------------------------------------- worker API
    function write(request) {
        if (!worker.running)
            worker.running = true;
        if (ready)
            worker.write(JSON.stringify(Object.assign({environment: Language.environment}, request)) + "\n");
    }
    function pathsOf(names) {
        const base = directory.replace(/\/$/, "");
        return names.map(name => base + "/" + name);
    }
    function open(names) { if (names.length) write({action: "open", paths: pathsOf(names)}); }
    function trash(names) { if (names.length) write({action: "trash", paths: pathsOf(names)}); }
    function rename(name, value) { write({action: "rename", path: pathsOf([name])[0], name: value}); }
    function moveInto(names, folder) { if (names.length) write({action: "move", paths: pathsOf(names), target: pathsOf([folder])[0]}); }
    function copy(names) { if (names.length) write({action: "copy", paths: pathsOf(names)}); }
    function cut(names) { if (names.length) write({action: "cut", paths: pathsOf(names)}); }
    function copyPath(names) { if (names.length) write({action: "copyPath", paths: pathsOf(names)}); }
    function paste(cell) { write({action: "paste", cell: cell || null, imageName: Language.tr("Imagen pegada.png", "Pasted image.png")}); }
    function newFolder(cell) { write({action: "newFolder", cell: cell || null, name: Language.tr("Nueva carpeta", "New folder")}); }
    function newFile(template, cell) {
        write({action: "newFile", template: template || "", cell: cell || null, name: Language.tr("Nuevo documento.txt", "New document.txt")});
    }
    function openTerminal(name) { write({action: "terminal", path: name ? pathsOf([name])[0] : directory}); }
    function reveal(name) { write({action: "reveal", path: pathsOf([name])[0]}); }
    function displaySettings() { write({action: "displaySettings"}); }
    function refresh() { write({action: "refresh"}); }
    function probeClipboard() { write({action: "clipboard"}); write({action: "templates"}); }
    function openFolder() { if (directory) Language.execDetached(["gio", "open", directory]); }
    // After a menu the desktop holds the keyboard for a moment, and Hyprland
    // ignores a window asking for the focus meanwhile: wait and then give it.
    function openTickTick() { tickTickTimer.restart(); }
    Timer {
        id: tickTickTimer
        interval: 160
        onTriggered: {
            if (ToplevelManager.toplevels.values.some(entry => String(entry.appId).toLowerCase() === "ticktick"))
                Language.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.focus({ window = "class:^(?i:ticktick)$" }))']);
            else
                Language.execDetached(["gtk-launch", "ticktick"]);
        }
    }
    // The universal search owns wallpaper browsing; shell.qml routes this.
    function changeWallpaper() { wallpaperRequested(); }

    // ----------------------------------------------------------------- icons
    property var iconCache: ({})
    readonly property string iconThemeKey: Theme.iconTheme
    onIconThemeKeyChanged: iconCache = {}
    // The icon map is reloaded from its own file, which can land after the theme name changes:
    // a result cached in between would keep the previous theme's icon.
    readonly property var iconMapKey: Theme.iconMap
    onIconMapKeyChanged: iconCache = {}
    function resolveIcon(name) {
        if (!name)
            return "";
        if (name.startsWith("/"))
            return "file://" + name;
        const themed = Theme.themedIcon(name);
        if (themed !== name)
            return themed.startsWith("/") ? "file://" + themed : themed;
        return Quickshell.iconPath(name, true) || "";
    }
    function iconSource(item) {
        if (!item)
            return "";
        const id = (item.icons || []).join("|") + (item.dir ? "/" : "");
        if (iconCache[id] !== undefined)
            return iconCache[id];
        let source = "";
        for (const name of item.icons || []) {
            source = resolveIcon(name);
            if (source)
                break;
        }
        if (!source)
            source = resolveIcon(item.dir ? "folder" : item.kind === "apps" ? "application-x-executable" : "text-x-generic")
                || Quickshell.iconPath("application-x-executable");
        iconCache[id] = source;
        return source;
    }

    // -------------------------------------------------------------- plumbing
    function applyRename(from, to) {
        const patch = {};
        const moved = source => {
            const next = Object.assign({}, source);
            next[to] = next[from];
            delete next[from];
            return next;
        };
        const listed = names => names.map(name => name === from ? to : name);
        if (positions[from])
            patch.positions = moved(positions);
        if (order.includes(from))
            patch.order = listed(order);
        if (Object.values(layouts).some(entry => entry.positions?.[from] || entry.order?.includes(from)))
            patch.layouts = Outputs.mapLayouts(layouts, entry => {
                if (entry.positions?.[from]) entry.positions = moved(entry.positions);
                if (entry.order) entry.order = listed(entry.order);
                return entry;
            });
        if (excluded.includes(from))
            patch.excluded = excluded.map(name => name === from ? to : name);
        if (Object.keys(patch).length)
            update(patch);
    }
    function pruneLayout() {
        // Forget layout entries for files that no longer exist.
        if (!preferencesReady || !ready)
            return;
        const present = {};
        for (const item of items) present[item.name] = true;
        let changed = false;
        const kept = source => {
            const next = {};
            for (const name in source) {
                if (present[name]) next[name] = source[name];
                else changed = true;
            }
            return next;
        };
        const nextPositions = kept(positions);
        const nextLayouts = Outputs.mapLayouts(layouts, entry => {
            if (entry.positions) entry.positions = kept(entry.positions);
            if (entry.order) entry.order = entry.order.filter(name => present[name]);
            return entry;
        });
        const nextOrder = order.filter(name => present[name]);
        const nextExcluded = excluded.filter(name => present[name]);
        if (changed || nextOrder.length !== order.length || nextExcluded.length !== excluded.length)
            update({positions: nextPositions, order: nextOrder, excluded: nextExcluded, layouts: nextLayouts});
    }

    Timer {
        id: saveTimer
        interval: 350
        onTriggered: storage.setText(JSON.stringify(store.preferences, null, 2))
    }
    Timer {
        id: pruneTimer
        interval: 4000
        onTriggered: store.pruneLayout()
    }

    FileView {
        id: storage
        path: Paths.desktopState
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (!value || typeof value !== "object" || Array.isArray(value))
                    throw new Error("invalid");
                store.preferences = value;
                store.preferencesReady = true;
            } catch (e) {
                // Never overwrite a file we could not read.
                store.error = Language.tr("No se pudieron leer los ajustes del escritorio.", "Could not read the desktop settings.");
            }
        }
        onLoadFailed: failure => {
            store.preferencesReady = failure === FileViewError.FileNotFound;
            if (!store.preferencesReady)
                store.error = Language.tr("No se pudieron cargar los ajustes del escritorio.", "Could not load the desktop settings.");
        }
        onSaveFailed: store.error = Language.tr("No se pudieron guardar los ajustes del escritorio.", "Could not save the desktop settings.")
    }

    Process {
        id: worker
        command: ["python3", "-u", Paths.script("desktop-files.py")]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let data;
                try {
                    data = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (data.type === "ready") {
                    store.ready = true;
                    store.directory = data.directory;
                    store.templates = data.templates || [];
                } else if (data.type === "items") {
                    store.directory = data.directory;
                    store.items = data.items || [];
                    store.revision++;
                    pruneTimer.restart();
                } else if (data.type === "thumb") {
                    store.items = store.items.map(item => item.path === data.path ? Object.assign({}, item, {thumb: data.thumb}) : item);
                } else if (data.type === "templates") {
                    store.templates = data.items || [];
                } else if (data.type === "clipboard") {
                    store.clipboardHasFiles = !!data.files;
                    store.clipboardHasImage = !!data.image;
                    if (Array.isArray(data.cut))
                        store.cutNames = data.cut.map(path => path.split("/").pop());
                } else if (data.type === "created") {
                    store.created(data.name, !!data.rename, data.cell || null);
                } else if (data.type === "renamed") {
                    store.applyRename(data.from, data.to);
                    store.renamed(data.from, data.to);
                } else if (data.type === "pasted") {
                    store.cutNames = [];
                    store.pasted(data.names || [], data.cell || null);
                } else if (data.type === "error") {
                    store.error = data.message || "";
                    errorTimer.restart();
                    Language.execDetached(["notify-send", "-a", "Quickshell", Language.tr("Escritorio", "Desktop"), store.error]);
                }
            }
        }
        onExited: {
            store.ready = false;
            restartTimer.restart();
        }
    }
    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: worker.running = true
    }
    Timer {
        id: errorTimer
        interval: 6000
        onTriggered: store.error = ""
    }

    IpcHandler {
        target: "desktop"
        function refresh(): void { store.refresh(); }
        function enable(): void { store.setEnabled(true); }
        function disable(): void { store.setEnabled(false); }
        function toggle(): void { store.setEnabled(!store.enabled); }
        function organize(): void { store.organize(); }
        function ungroup(): void { store.ungroup(); }
        function toggleCollections(): void { store.toggleCollections(); }
        function settings(): void { store.settingsRequested(); }
        function countdowns(style: string): string {
            if (style === "off" || style === "on")
                store.setWidgetEnabled("countdowns", style === "on");
            else if (Countdowns.STYLES.includes(style))
                store.setCountdownStyle(style);
            return JSON.stringify({enabled: store.countdownEnabled, style: store.countdownStyle, size: store.widgetSize,
                position: store.widgetPlaceOn("countdowns", store.widgetScreens("countdowns")[0] || ""), screens: store.widgetScreens("countdowns"), shown: store.visibleCountdowns.length, total: store.countdowns.length});
        }
        // id: one of Widgets.IDS; value: on, off or "" to only ask.
        function widget(id: string, value: string): string {
            if (Widgets.IDS.includes(id) && ["on", "off"].includes(value))
                store.setWidgetEnabled(id, value === "on");
            return JSON.stringify(Object.assign({}, ...Widgets.IDS.map(id => ({[id]: {enabled: store.widgetEnabled(id), screens: store.widgetScreens(id)}}))));
        }
        // widget: all, icons or one of Widgets.IDS; monitor: a name, "*" for all of them
        // or "" for a widget to follow the general choice.
        function monitor(widget: string, name: string): string {
            if (name === "" || name === Outputs.ALL || store.monitorNames.includes(name)) {
                if (widget === "all" && name)
                    store.setMonitor(name);
                else if (["icons"].concat(Widgets.IDS).includes(widget))
                    store.setWidgetMonitor(widget, name);
            }
            return JSON.stringify(Object.assign({general: store.monitorChoice, icons: store.iconScreens},
                ...Widgets.IDS.map(id => ({[id]: store.widgetScreens(id)}))));
        }
        function status(): string {
            return JSON.stringify({enabled: store.enabled, ready: store.ready, directory: store.directory, items: store.items.length,
                organized: store.organized, hidden: store.collectionsHidden,
                screen: store.iconScreen, screens: store.iconScreens, error: store.error});
        }
    }
}
