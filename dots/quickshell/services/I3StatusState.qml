pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// One shared i3status-style poller for every i3 bar. It only runs while the
// i3 desktop style is active. Defaults live in config/i3-status.json; changes
// made in Settings are saved to state/i3-status.json, which the poller prefers.
Singleton {
    id: state

    property var blocks: []
    // The settings in use: the saved copy, else the shipped defaults.
    readonly property var settings: saved ?? defaults
    readonly property bool customized: saved !== null
    property var saved: null
    property var defaults: ({modules: []})

    function parse(text) {
        try {
            const data = JSON.parse(text);
            return data && Array.isArray(data.modules) ? data : null;
        } catch (e) {
            return null;
        }
    }
    // A saved copy older than a new default module still shows it, in place
    // (scripts/i3_status.py does the same).
    function withNewModules(data) {
        if (!data)
            return null;
        const present = data.modules.map(m => m?.type);
        (defaults.modules || []).forEach((module, index) => {
            if (!present.includes(module.type))
                data.modules.splice(Math.min(index, data.modules.length), 0, Object.assign({}, module));
        });
        return data;
    }
    function save(next) {
        saved = next;
        stateFile.setText(JSON.stringify(next, null, 2) + "\n");
    }
    function copy() {
        return JSON.parse(JSON.stringify(settings));
    }
    function setPrivacy(key, value) {
        const next = copy();
        next.privacy = Object.assign({}, defaults.privacy, next.privacy, {[key]: value});
        save(next);
    }
    function setModule(index, key, value) {
        const next = copy();
        if (!next.modules[index])
            return;
        next.modules[index][key] = value;
        save(next);
    }
    // Back to config/i3-status.json.
    function reset() {
        saved = null;
        Quickshell.execDetached(["rm", "-f", "--", Quickshell.shellPath("state/i3-status.json")]);
    }

    FileView {
        path: Quickshell.shellPath("config/i3-status.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: state.defaults = state.parse(text()) ?? state.defaults
    }
    FileView {
        id: stateFile
        path: Quickshell.shellPath("state/i3-status.json")
        atomicWrites: true
        printErrors: false
        onLoaded: state.saved = state.withNewModules(state.parse(text()))
        onLoadFailed: state.saved = null
    }

    Process {
        id: poller
        running: DesktopStyle.i3
        command: ["python3", Quickshell.shellPath("scripts/i3_status.py")]
        onRunningChanged: if (!running && !DesktopStyle.i3)
            state.blocks = []
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (Array.isArray(data))
                        state.blocks = data;
                } catch (e) {}
            }
        }
    }
    // Restart the poller if it ever exits while i3 is still selected.
    Timer {
        interval: 3000
        running: DesktopStyle.i3 && !poller.running
        onTriggered: poller.running = true
    }
}
