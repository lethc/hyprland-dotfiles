pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// The light of each screen: the laptop's panel through logind (utils/brightness) and the
// external monitors over the video cable (utils/externalBrightness). A monitor that does not
// take it uses the gamma of hyprsunset, which darkens the image of every screen.
Scope {
    id: light

    required property var sunset
    // {name: {percent, max}} of the screens whose light can be changed.
    property var levels: ({})
    // The external monitors have been asked: those without a level do not take it.
    property bool asked: false
    readonly property var names: Quickshell.screens.map(screen => screen.name)
    readonly property string tools: Quickshell.env("HOME") + "/.config/hypr/dots/.scripts/utils/"
    // What is still to be written, {name: percent}: only the last value of each screen matters.
    property var queue: ({})
    property string writing: ""
    // Changed since the reading began, which would bring the earlier level back.
    property var touched: ({})

    // The wheel moved the level of an external monitor; the panel's comes from utils/brightness.
    signal stepped(string name)

    function builtin(name) { return /^(eDP|LVDS|DSI)/.test(name); }
    function own(name) { return !!levels[name]; }
    function ready(name) { return own(name) || (!builtin(name) && asked); }
    function level(name) { return own(name) ? levels[name].percent : sunset.brightness; }
    function minimum(name) { return own(name) ? 5 : 10; }

    function store(name, percent, max) {
        const next = Object.assign({}, levels);
        next[name] = {percent: percent, max: max};
        levels = next;
    }
    function change(name, value) {
        if (!Number.isFinite(value) || !ready(name)) return;
        if (!own(name)) { sunset.setBrightness(value); return; }
        const percent = Math.max(5, Math.min(100, Math.round(value)));
        store(name, percent, levels[name].max);
        touched[name] = true;
        queue[name] = percent;
        write();
    }
    // One notch of the wheel: the same steps of 10 % as the keys.
    function step(name, direction) {
        if (!ready(name)) return;
        if (!own(name)) { sunset.request(direction > 0 ? "increase" : "decrease"); return; }
        if (builtin(name)) {
            touched[name] = true;
            Quickshell.execDetached([tools + "brightness", direction > 0 ? "up" : "down"]);
            return;
        }
        const now = level(name);
        change(name, direction > 0 ? (Math.floor(now / 10) + 1) * 10 : Math.floor((now - 1) / 10) * 10);
        stepped(name);
    }
    // The keys changed the panel, and utils/brightness says to what.
    function heard(percent) {
        const name = names.find(name => builtin(name));
        if (!name) return;
        touched[name] = true;
        store(name, percent, 100);
    }
    function refresh() {
        if (reader.running) return;
        touched = Object.assign({[writing]: true}, queue);
        reader.running = true;
    }
    function write() {
        const name = Object.keys(queue)[0];
        if (writer.running || !name) return;
        const percent = queue[name];
        delete queue[name];
        writing = name;
        writer.command = builtin(name) ? [tools + "brightness", "set", String(percent)]
            : [tools + "externalBrightness", "set", name, String(percent), String(levels[name]?.max || 100)];
        writer.running = true;
    }
    // Lines of "name percent maximum"; the panel has no name there.
    function read(text) {
        const next = {}, found = {};
        for (const line of text.split("\n")) {
            const match = /^(\S+) (\d+) (\d+)$/.exec(line.trim());
            if (match) found[match[1] === "panel" ? names.find(name => builtin(name)) : match[1]] = {percent: Number(match[2]), max: Number(match[3])};
        }
        for (const name of names) {
            // A monitor that is waking up may not answer: what it had is still good.
            const entry = touched[name] ? levels[name] : found[name] || levels[name];
            if (entry) next[name] = entry;
        }
        levels = next;
        asked = true;
    }

    Component.onCompleted: refresh()
    onNamesChanged: { asked = false; settle.restart(); }

    Timer {
        // A monitor that has just been plugged in takes a while to answer.
        id: settle
        interval: 3000
        onTriggered: light.refresh()
    }
    Process {
        id: reader
        command: ["sh", "-c", 'level=$("$1" get) && echo "panel $level 100"; "$2" get', "sh", light.tools + "brightness", light.tools + "externalBrightness"]
        stdout: StdioCollector { onStreamFinished: light.read(text) }
    }
    Process {
        id: writer
        onExited: exitCode => Qt.callLater(() => {
            light.writing = "";
            // Nothing was changed: show what there is.
            if (exitCode !== 0) light.refresh();
            light.write();
        })
    }
    IpcHandler {
        target: "light"
        function status(): string { return JSON.stringify({screens: light.names.map(name => ({name: name, percent: light.level(name), own: light.own(name), ready: light.ready(name)}))}); }
        function change(name: string, percent: int): void { light.change(name, percent); }
    }
}
