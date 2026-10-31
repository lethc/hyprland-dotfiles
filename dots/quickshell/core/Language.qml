pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "LanguageLogic.js" as Logic

Scope {
    id: language
    property var snapshot: ({code: "es"})
    property string error: ""
    readonly property string code: snapshot.code || "es"
    readonly property bool translateTerminal: snapshot.terminalMode !== "original"
    readonly property bool english: code === "en_GB"
    readonly property string localeName: Logic.localeName(code)
    readonly property var locale: Qt.locale(localeName)
    readonly property string displayName: english ? "English (United Kingdom)" : "Español"
    readonly property bool busy: process.running
    readonly property var environment: Object.assign({}, Logic.environment(code), snapshot.environment || {})
    readonly property string manager: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/language/manager.py"
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/hypr-language/current.json"
    property string pendingOutput: ""
    function tr(spanish, british) { return english ? british : spanish; }
    function t(text) { return Logic.text(code, text); }
    // Only for descriptions authored by this configuration, never app content.
    function shortcut(text) {
        if (!english) return text;
        let translated = t(text);
        const prefixes = ["Enfocar ventana hacia ", "Intercambiar ventana hacia ", "Ir al espacio ", "Mover ventana al espacio ", "Mover ventana a ", "Mostrar u ocultar "];
        if (translated === text) {
            for (const prefix of prefixes) {
                if (text.startsWith(prefix)) { translated = t(prefix) + text.slice(prefix.length); break; }
            }
        }
        for (const key of ["Impr Pant", "Botón izquierdo", "Botón derecho", "Rueda arriba", "Rueda abajo"])
            translated = translated.split(key).join(t(key));
        return translated;
    }
    function systemText(text) {
        if (!english || typeof text !== "string") return text;
        const parts = text.split(" · ");
        return parts.map(part => t(part)).join(" · ").replace(/ hilos$/, " threads").replace(/ de la capacidad original$/, " of original capacity");
    }
    function select(value) {
        if (busy || !["es", "en_GB"].includes(value)) return;
        error = "";
        pendingOutput = "";
        process.command = ["python3", manager, "set", value];
        process.running = true;
    }
    function setTerminalTranslation(enabled) {
        if (busy || typeof enabled !== "boolean") return;
        error = "";
        pendingOutput = "";
        process.command = ["python3", manager, "terminal", enabled ? "interface" : "original"];
        process.running = true;
    }
    function refresh() {
        if (busy) return;
        pendingOutput = "";
        process.command = ["python3", manager, "status"];
        process.running = true;
    }
    function execDetached(args) {
        const context = Array.isArray(args) ? {command: args} : Object.assign({}, args);
        context.environment = Object.assign({}, environment, context.environment || {});
        Quickshell.execDetached(context);
    }
    function launch(app) {
        if (!app || !app.command || !app.command.length) return;
        Quickshell.execDetached({command: app.command, workingDirectory: app.workingDirectory, environment: environment});
    }
    Component.onCompleted: refresh()
    FileView {
        path: language.statePath
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { const data = JSON.parse(text()); if (["es", "en_GB"].includes(data.code)) language.snapshot = data; } catch (e) {}
        }
    }
    Process {
        id: process
        stdout: StdioCollector { onStreamFinished: language.pendingOutput = text }
        onExited: (exitCode, exitStatus) => {
            try {
                const data = JSON.parse(language.pendingOutput);
                if (exitCode !== 0 || data.error) language.error = data.error || language.tr("No se pudo cambiar el idioma.", "Could not change language.");
                else { language.snapshot = data; language.error = ""; }
            } catch (e) { language.error = language.tr("El control de idioma no respondió.", "Language control did not respond."); }
            // Restore a user's toggled switch after a failed write.
            if (language.error) language.snapshot = Object.assign({}, language.snapshot);
        }
    }
}
