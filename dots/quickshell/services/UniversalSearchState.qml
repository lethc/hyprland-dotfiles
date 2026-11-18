pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

Scope {
    id: store
    property var items: []
    property var answer: null
    property var preview: ({})
    property bool busy: false
    property bool ready: false
    property bool indexing: false
    property int indexedCount: 0
    property int serial: 0
    property int previewSerial: 0
    property var pending: null
    property string error: ""
    property string pendingOpen: ""
    // Previews that arrive after the results, by path: {thumb} or {text}.
    property var thumbs: ({})
    property bool preferencesReady: false
    property var enabledSources: ["apps", "files", "actions", "clipboard", "bookmarks", "config", "herdr", "web", "online"]
    signal openRequested(string mode)
    signal filesChanged()
    property var rawEngines: []
    // iconFile: the engine's logo in its brand colour from assets/engine-icons;
    // near-black brands have a light variant for dark themes ('' keeps the globe).
    function engineIcon(item) {
        const name = !Appearance.light && item.iconOnDark ? item.iconOnDark : item.icon;
        return /^[a-z0-9-]+\.svg$/.test(name || "") ? Quickshell.shellPath("assets/engine-icons/" + name) : "";
    }
    readonly property var engines: rawEngines.map(item => ({value: item.id, label: Language.english ? item.label : item.label_es || item.label, url: item.url, aliases: [item.label, item.label_es || item.label],
        iconFile: engineIcon(item)}))
    function write(value) { if (ready && worker.running) worker.write(JSON.stringify(value) + "\n"); }
    function search(mode, query, scope, kind) {
        serial++;
        answer = null;
        error = "";
        busy = true;
        pending = {action: "search", id: serial, mode: mode, query: query, scope: scope, kind: kind, english: Language.english, enabled: enabledSources};
        if (!worker.running) worker.running = true;
        if (ready) write(pending);
    }
    function look(item) {
        previewSerial++;
        preview = {loading: true, title: item.title};
        write({action: "preview", id: previewSerial, item: item});
    }
    function activate(item, verb = "open") { write({action: "activate", item: item, verb: verb, environment: Language.environment}); }
    function reindex() { write({action: "reindex"}); }
    function cancel() {
        serial++; previewSerial++; pending=null;busy=false;
        write({action: "close"});
    }
    function clear() { cancel();items=[];answer=null;preview={}; }
    function toggleSource(source) {
        enabledSources = enabledSources.includes(source) ? enabledSources.filter(s => s !== source) : enabledSources.concat([source]);
        if (preferencesReady) preferences.setText(JSON.stringify({version: 1, sources: enabledSources}, null, 2));
    }
    FileView {
        id: engineFile
        onLoaded: { try { store.rawEngines = JSON.parse(text()); } catch (e) {} }
        path: Quickshell.shellPath("assets/WebSearchEngines.json")
        blockLoading: true
    }
    FileView {
        id: preferences
        path: Quickshell.shellPath("state/search.json")
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (Array.isArray(data.sources)) store.enabledSources = data.sources.filter(s => typeof s === "string");
                store.preferencesReady = true;
            } catch (e) { store.error = Language.tr("Preferencias de búsqueda inválidas.", "Invalid search preferences."); }
        }
        onLoadFailed: failure => store.preferencesReady = failure === FileViewError.FileNotFound
    }
    Process {
        id: worker
        // The worker uses GIO to respect Markdown and other file associations.
        command: ["python3", "-u", Paths.script("universal-search.py")]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data.type === "ready") {
                        store.ready = true;
                        if (store.pending) store.write(store.pending);
                    } else if (data.type === "index") {
                        store.indexing = data.indexing;
                        store.indexedCount = data.count;
                        if (data.error) store.error = data.error;
                    } else if (data.type === "changed") store.filesChanged();
                    else if (data.type === "results" && data.id === store.serial) {
                        store.items = data.items || []; store.busy = false;
                        if (data.error) store.error = data.error;
                    } else if (data.type === "answer" && data.id === store.serial) store.answer = data.answer;
                    else if (data.type === "preview" && data.id === store.previewSerial) store.preview = data.preview;
                    else if (data.type === "thumb" && data.path) {
                        const next = Object.keys(store.thumbs).length > 400 ? {} : Object.assign({}, store.thumbs);
                        next[data.path] = {thumb: data.thumb || "", text: data.text || ""};
                        store.thumbs = next;
                    }
                    else if (data.type === "actionError") {
                        store.error = data.error;
                        Language.execDetached(["notify-send", Language.tr("Búsqueda universal", "Universal search"), data.error]);
                    }
                } catch (e) { console.warn("Universal search: invalid worker response"); }
            }
        }
        onExited: {
            store.ready = false; store.busy = false;
            store.error = Language.tr("El servicio de búsqueda se detuvo. Abre el buscador para reintentarlo.", "Search service stopped. Reopen search to retry.");
        }
    }
    Timer {
        interval: 100
        repeat: true
        running: store.pendingOpen.length > 0
        onTriggered: store.openRequested(store.pendingOpen)
    }
    IpcHandler {
        target: "search"
        function open(mode: string): void {
            if (["all", "apps", "files", "actions", "clipboard", "pinned", "bookmarks", "config", "herdr", "wallpaper", "places", "web"].includes(mode)) { store.pendingOpen = mode; store.openRequested(mode); }
        }
        function status(): string { return JSON.stringify({ready: store.ready, busy: store.busy, indexing: store.indexing, count: store.indexedCount, error: store.error}); }
    }
}
