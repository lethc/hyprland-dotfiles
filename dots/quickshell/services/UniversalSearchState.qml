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
    // Translator (mode "translate"): the chosen pair, the latest result and the
    // language names the worker sends on start ({code: [es, en]}).
    property string translateFrom: "es"
    property string translateTo: "en"
    property var translation: null
    property string translationError: ""
    property bool translating: false
    property int translateSerial: 0
    // Dictionary (mode "dictionary"): what each language says of the word, {es, en}.
    // Those of the previous word stay until the first answer about the new one.
    property var definitions: ({})
    property bool defining: false
    property int defineSerial: 0
    property int definitionsSerial: 0
    property var pendingDefinition: null
    // Same list as LANGUAGES in scripts/universal_translate.py (a test keeps
    // them equal); the worker resends it when it starts.
    property var languageNames: ({"auto": ["Detectar idioma", "Detect language"], "es": ["Español", "Spanish"], "en": ["Inglés", "English"], "pt": ["Portugués", "Portuguese"], "fr": ["Francés", "French"], "de": ["Alemán", "German"], "it": ["Italiano", "Italian"], "ca": ["Catalán", "Catalan"], "nl": ["Neerlandés", "Dutch"], "ru": ["Ruso", "Russian"], "uk": ["Ucraniano", "Ukrainian"], "pl": ["Polaco", "Polish"], "tr": ["Turco", "Turkish"], "ar": ["Árabe", "Arabic"], "hi": ["Hindi", "Hindi"], "ja": ["Japonés", "Japanese"], "ko": ["Coreano", "Korean"], "zh-CN": ["Chino (simplificado)", "Chinese (Simplified)"], "qu": ["Quechua", "Quechua"]})
    readonly property var languages: Object.keys(languageNames).map(code => ({value: code, label: languageNames[code][Language.english ? 1 : 0]}))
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
        serial++; previewSerial++; translateSerial++; defineSerial++; pending=null;pendingDefinition=null;busy=false;translating=false;defining=false;
        write({action: "close"});
    }
    function clear() { cancel();items=[];answer=null;preview={};translation=null;translationError="";definitions={}; }
    function savePreferences() {
        if (preferencesReady) preferences.setText(JSON.stringify({version: 1, sources: enabledSources, translateFrom: translateFrom, translateTo: translateTo}, null, 2));
    }
    function toggleSource(source) {
        enabledSources = enabledSources.includes(source) ? enabledSources.filter(s => s !== source) : enabledSources.concat([source]);
        savePreferences();
    }
    function translate(text) {
        translateSerial++;
        translationError = "";
        if (!text.trim()) { translation = null; translating = false; return; }
        translating = true;
        const request = {action: "translate", id: translateSerial, text: text, from: translateFrom, to: translateTo};
        if (!worker.running) worker.running = true;
        if (ready) write(request); else pendingTranslation = request;
    }
    // The same word in the other language, when the answer has both («actual?»).
    function swapAnswer() {
        if (!answer?.other) return;
        const other = answer.other;
        answer = Object.assign({}, other, {other: Object.assign({}, answer, {other: undefined})});
    }
    property var pendingTranslation: null
    function define(text) {
        defineSerial++;
        pendingDefinition = null;
        defining = !!text.trim() && enabledSources.includes("online");
        if (!defining) { definitions = {}; return; }
        const request = {action: "define", id: defineSerial, text: text};
        if (!worker.running) worker.running = true;
        if (ready) write(request); else pendingDefinition = request;
    }
    function defined(id, language, result) {
        if (id !== defineSerial) return;
        const next = definitionsSerial === id ? Object.assign({}, definitions) : {};
        next[language] = result;
        definitionsSerial = id;
        definitions = next;
        defining = !(next.es && next.en) && !Object.values(next).some(entry => entry.state === "found");
    }
    function setLanguages(from, to) {
        if (to === "auto" || !from || !to) return;
        translateFrom = from; translateTo = to;
        savePreferences();
    }
    // Swap the pair; a detected source language becomes the new target.
    // Returns the text to translate next (the current translation, if any).
    function swapLanguages() {
        const detected = translation?.detected && translation.detected !== "auto" ? translation.detected : "";
        const from = translateFrom === "auto" ? (detected || (translateTo === "es" ? "en" : "es")) : translateFrom;
        const next = translation?.text || "";
        setLanguages(translateTo, from);
        return next;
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
                if (typeof data.translateFrom === "string") store.translateFrom = data.translateFrom;
                if (typeof data.translateTo === "string" && data.translateTo !== "auto") store.translateTo = data.translateTo;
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
                        if (data.languages) store.languageNames = data.languages;
                        if (store.pending) store.write(store.pending);
                        if (store.pendingTranslation) { store.write(store.pendingTranslation); store.pendingTranslation = null; }
                        if (store.pendingDefinition) { store.write(store.pendingDefinition); store.pendingDefinition = null; }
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
                    else if (data.type === "definition") store.defined(data.id, data.language, data.result);
                    else if (data.type === "translation" && data.id === store.translateSerial) {
                        store.translating = false;
                        const next = data.result || null;
                        // Keep the same object for an unchanged result, so the shown
                        // text (and any selection in it) is not reset.
                        const same = next && store.translation && next.text === store.translation.text && next.target === store.translation.target;
                        if (!same) store.translation = next;
                        store.translationError = data.error || "";
                    }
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
            if (["all", "apps", "files", "actions", "clipboard", "pinned", "bookmarks", "config", "herdr", "wallpaper", "places", "web", "translate", "layout", "emoji", "dictionary"].includes(mode)) { store.pendingOpen = mode; store.openRequested(mode); }
        }
        function status(): string { return JSON.stringify({ready: store.ready, busy: store.busy, indexing: store.indexing, count: store.indexedCount, error: store.error}); }
    }
}
