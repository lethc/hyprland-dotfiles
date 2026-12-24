pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "ScreenRecorderLogic.js" as Logic

// The recording of the screen, for the bar's control, its panel and `qs ipc call screen-recorder`.
// scripts/screen-record.py does it in a process of its own and tells here how it goes.
Scope {
    id: recorder

    // What to record, as it was left: {area, sound, microphone, cursor}.
    property var options: Logic.options("")
    property var state: Logic.read("")
    property double now: 0
    readonly property string phase: state.phase
    // From the choice of the area to the end of the file.
    readonly property bool active: phase !== "idle"
    readonly property bool paused: phase === "paused"
    readonly property bool running: phase === "recording" || paused
    readonly property string time: Logic.clock(Logic.elapsed(state, now))
    readonly property string last: state.last
    readonly property string subject: state.area ? Language.tr("Un área", "An area") : Language.tr("Pantalla", "Screen") + " " + state.output
    readonly property string heard: state.sound && state.microphone ? Language.tr("con sonido y micrófono", "with sound and microphone")
        : state.sound ? Language.tr("con sonido", "with sound") : state.microphone ? Language.tr("con micrófono", "with microphone") : Language.tr("sin sonido", "without sound")
    readonly property string summary: phase === "choosing" ? Language.tr("Elige el área: arrastra o pulsa una ventana", "Choose the area: drag, or click a window")
        : phase === "starting" ? Language.tr("Empezando…", "Starting…")
        : phase === "saving" ? Language.tr("Guardando…", "Saving…")
        : running ? subject + " · " + heard : ""

    function run(args) {
        Language.execDetached(["python3", Paths.script("screen-record.py")].concat(args));
    }
    function setOption(name, value) {
        options = Object.assign({}, options, {[name]: value});
        storage.setText(JSON.stringify(options, null, 2) + "\n");
    }
    function start(output) {
        if (!active && output)
            run(Logic.startArguments(options, output, String(Theme.accent), Language.english));
    }
    function stop() {
        if (active)
            run(["stop"]);
    }
    function pause() {
        if (running)
            run(["pause"]);
    }
    function view() {
        if (last)
            Language.execDetached(["xdg-open", last]);
    }
    function reveal() {
        run(["reveal"]);
    }

    onStateChanged: now = Date.now()
    Timer {
        interval: 250
        repeat: true
        running: recorder.phase === "recording"
        onTriggered: recorder.now = Date.now()
    }
    // Leaves the file there to watch, and corrects it if a recorder died or the last video is gone.
    function check() {
        checking.running = true;
    }
    Process {
        id: checking
        command: ["python3", Paths.script("screen-record.py"), "check"]
        running: true
        onExited: progress.reload()
    }
    FileView {
        id: progress
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr-screen-record/state.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: recorder.state = Logic.read(text())
    }
    FileView {
        id: storage
        path: Paths.screenRecorderState
        atomicWrites: true
        blockLoading: true
        printErrors: false
        onLoaded: recorder.options = Logic.options(text())
    }
}
