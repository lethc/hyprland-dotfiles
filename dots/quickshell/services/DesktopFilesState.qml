pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"
import "DesktopLayout.js" as Layout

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
    signal settingsRequested(string screenName)
    signal wallpaperRequested()

    // The whole desktop (icons and the right-click menu over the wallpaper).
    readonly property bool enabled: preferences.enabled !== false
    readonly property bool autoArrange: preferences.autoArrange === true
    readonly property int iconSizeIndex: Number.isInteger(preferences.iconSize) ? Math.max(0, Math.min(4, preferences.iconSize)) : 1
    // The organizer is available by default; nothing is grouped until requested.
    readonly property bool organizer: preferences.organizer !== false
    readonly property bool organized: organizer && preferences.organized === true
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
    // Icons live on one monitor: the chosen one, else Hyprland's first monitor.
    readonly property string iconScreen: monitorNames.includes(monitorPreference) ? monitorPreference : monitorNames[0] || ""
    readonly property var settings: ({
            organizer: organizer,
            organized: organized,
            categories: categories,
            excluded: excluded
        })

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
    function setOrganizer(value) {
        update(value ? {organizer: true} : {organizer: false, organized: false, collectionsHidden: false});
    }
    function setCategory(id, value) {
        if (!Layout.CATEGORIES.includes(id))
            return;
        const next = Object.assign({}, categories);
        next[id] = !!value;
        update({categories: next});
    }
    function setHideShortcut(value) { update({hideShortcut: !!value}); }
    function setLabelStyle(value) { update({labelStyle: ["pill", "macos", "classic"].includes(value) ? value : "classic"}); }
    function setMonitor(name) { update({monitor: name}); }
    function setSort(value) {
        // A new sort order rearranges every icon, as on other desktops.
        update({sort: value, positions: {}, order: []});
    }
    function organize() {
        if (organizer)
            update({organized: true, excluded: [], collectionsHidden: false});
    }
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
    function setLayout(positionsValue, orderValue, excludedValue) {
        const patch = {};
        if (positionsValue !== undefined) patch.positions = positionsValue;
        if (orderValue !== undefined) patch.order = orderValue;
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
        if (positions[from]) {
            const next = Object.assign({}, positions);
            next[to] = next[from];
            delete next[from];
            patch.positions = next;
        }
        if (order.includes(from))
            patch.order = order.map(name => name === from ? to : name);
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
        const nextPositions = {};
        let changed = false;
        for (const name in positions) {
            if (present[name]) nextPositions[name] = positions[name];
            else changed = true;
        }
        const nextOrder = order.filter(name => present[name]);
        const nextExcluded = excluded.filter(name => present[name]);
        if (changed || nextOrder.length !== order.length || nextExcluded.length !== excluded.length)
            update({positions: nextPositions, order: nextOrder, excluded: nextExcluded});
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
        function settings(): void { store.settingsRequested(Hyprland.focusedMonitor?.name || store.iconScreen); }
        function status(): string {
            return JSON.stringify({enabled: store.enabled, ready: store.ready, directory: store.directory, items: store.items.length,
                organizer: store.organizer, organized: store.organized, hidden: store.collectionsHidden,
                screen: store.iconScreen, error: store.error});
        }
    }
}
