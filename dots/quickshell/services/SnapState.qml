pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../panels/SnapLogic.js" as Logic
import "NativeMaximize.js" as NativeMaximize
import "../panels/SnapAssistLogic.js" as Assist

Scope {
    id: state
    required property bool enabled
    property bool available: false
    property var bridgeStatus: ({})
    property bool shown: false
    property string monitorName: ""
    property var drag: null
    property var selection: null
    property var pending: null
    property var nativeQueue: []
    property var nativeRequest: null
    property string error: ""
    property var assist: null
    property int activeSlot: 0
    property int serial: 0
    property var dropRequest: null
    // A window released outside the picker, at a point of its monitor: the strip of workspaces takes it.
    signal dropped(var window, real x, real y)
    readonly property bool busy: dropper.running || worker.running || nativeWorker.running || nativeQueue.length > 0
    readonly property var candidates: assist?.candidates || []
    readonly property var zones: assist ? Assist.remaining(assist.anchorRect, assist.baseZones, assist.fixed) : []
    // The zones whose window is on its way: Snap Assist leaves them clear.
    readonly property var filling: worker.running && pending ? pending.placements.map(item => item.rect) : []
    readonly property var automaticPlacement: Assist.automaticPlacement(assist)
    onAssistChanged: Qt.callLater(completeLastWindow)
    onBusyChanged: if (!busy) Qt.callLater(completeLastWindow)
    function completeLastWindow() {
        // stdout can publish the next context before the previous worker exits.
        // Reuse the serialized, identity-checked manual placement path once idle.
        if (busy || error || drag || shown || !automaticPlacement) return;
        activeSlot = 0;
        placeWindow(automaticPlacement.window);
    }
    property point cursor: Qt.point(0, 0)
    readonly property var layouts: Logic.options(definitions.layouts, monitorData, insets)
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === monitorName)
    readonly property var monitorData: monitor?.lastIpcObject
    // The workspace a window would be dropped on, and what a desktop widget takes from it.
    readonly property string workspaceName: monitorData?.specialWorkspace?.name || monitor?.activeWorkspace?.name || ""
    readonly property var insets: WidgetSpace.insets(monitorName, assist?.workspace || workspaceName)

    Timer {
        id: styleDelay
        interval: 80
        running: true
        onTriggered: {
            if (styleWorker.running) { restart(); return; }
            if (AppearanceSettings.ready) styleWorker.running=true;
        }
    }
    Connections {
        target: AppearanceSettings
        function onSnapFlushChanged() { styleDelay.restart(); }
        function onSnapFullCornersChanged() { styleDelay.restart(); }
        function onReadyChanged() { styleDelay.restart(); }
    }
    Process {
        id: styleWorker
        command: ["hyprctl","eval",'require("config.window_geometry").set_snap_flush('+ (AppearanceSettings.snapFlush ? "true" : "false") +',"'+ AppearanceSettings.snapFullCorners +'")']
        stdout: StdioCollector { onStreamFinished: if (text.trim()!=="ok") console.warn("Snap style: " + text) }
    }
    function retryBridge() {
        if (state.enabled && !loader.running) {
            state.error = "";
            loader.running = true;
        }
    }
    function appName(window) {
        return DesktopEntries.heuristicLookup(window?.appId || "")?.name || window?.appId || Language.t("Aplicación");
    }
    function icon(window) {
        const name = DesktopEntries.heuristicLookup(window?.appId || "")?.icon || window?.appId || "application-x-executable";
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true);
    }
    function openAssist(context) {
        error = "";
        activeSlot = 0;
        monitorName = context.monitor;
        assist = context.candidates.length && Assist.remaining(context.anchorRect, context.baseZones, context.fixed).length ? context : null;
    }
    function dismissAssist() {
        assist = null;
        error = "";
    }
    function removeCandidate(address) {
        if (!assist)
            return;
        if (assist.anchor.address === address || (assist.fixed || []).some(w => w.address === address)) {
            dismissAssist();
            return;
        }
        const remaining = candidates.filter(w => w.address !== address);
        if (!remaining.length) {
            dismissAssist();
            return;
        }
        if (remaining.length !== candidates.length)
            assist = Object.assign({}, assist, {candidates: remaining});
    }
    function placeWindow(window) {
        if (busy || !assist || !zones[activeSlot] || !candidates.some(w => w.address === window.address && w.stableId === window.stableId))
            return;
        error = "";
        pending = {
            action: "assist",
            serial: serial,
            context: assist,
            placements: Assist.placements(assist, window, zones[activeSlot])
        };
        worker.running = true;
    }

    function startNativeRequest() {
        if (nativeWorker.running || worker.running || dropper.running || !nativeQueue.length)
            return;
        nativeRequest = nativeQueue[0];
        nativeQueue = nativeQueue.slice(1);
        nativeWorker.running = true;
    }
    function luaRect(rect) {
        return "{" + rect.map(Number).join(",") + "}";
    }
    // In one step inside Hyprland, so that the windows start moving in the same frame.
    function dropCode(request) {
        if (!request || !/^0x[0-9a-fA-F]+$/.test(request.address))
            return "return ''";
        return 'return require("config.snap_layout").drop({address=' + JSON.stringify(request.address)
            + ",pid=" + Number(request.expectedPid) + ",stable=" + Number(request.stableId)
            + ",monitor=" + JSON.stringify(request.monitor) + ",zone=" + luaRect(request.zone)
            + ",zones={" + request.zones.map(luaRect).join(",") + "}})";
    }
    function consume(data) {
        const native = NativeMaximize.request(data);
        if (native) {
            ++serial;
            shown = false;
            selection = null;
            drag = null;
            dismissAssist();
            nativeQueue = nativeQueue.concat([native]);
            startNativeRequest();
            return;
        }
        const values = data.split(",");
        if (values[0] !== "quickshell-snap" || values.length !== 8)
            return;
        const next = {
            address: values[2],
            expectedPid: Number(values[3]),
            stableId: Number(values[4]),
            monitor: values[5]
        };
        if (values[1] === "end") {
            const m = monitorData;
            const width = m ? (m.transform % 2 ? m.height : m.width) / m.scale : 0;
            const dropped = m ? Logic.drop(layouts, width, Number(values[6]) - m.x, Number(values[7]) - m.y, shown) : null;
            if (shown && dropped && Logic.sameDrag(drag, next) && monitorName === next.monitor && !state.busy) {
                const zones = layouts[dropped.layout].zones;
                dropRequest = Object.assign({}, next, {
                    zone: zones[dropped.zone],
                    zones: zones,
                    serial: serial
                });
                dropper.running = true;
            } else if (m && !dropped && Logic.sameDrag(drag, next) && monitorName === next.monitor) {
                state.dropped(next, Number(values[6]) - m.x, Number(values[7]) - m.y);
            }
            shown = false;
            selection = null;
            drag = null;
            return;
        }
        if (values[1] !== "move" || !available)
            return;
        const newGesture = !drag || drag.address !== next.address || drag.expectedPid !== next.expectedPid || drag.stableId !== next.stableId;
        if (newGesture) {
            ++serial;
            if (assist)
                dismissAssist();
        }
        if (newGesture || monitorName !== next.monitor) {
            shown = false;
            selection = null;
        }
        monitorName = next.monitor;
        drag = next;
        const m = monitorData;
        if (!m)
            return;
        cursor = Qt.point(Number(values[6]) - m.x, Number(values[7]) - m.y);
        if (cursor.y <= 24 && cursor.y >= 0)
            shown = true;
        if (cursor.y > 208)
            shown = false;
        const width = (m.transform % 2 ? m.height : m.width) / m.scale;
        selection = Logic.drop(layouts, width, cursor.x, cursor.y, shown);
        watchdog.restart();
    }
    FileView {
        path: Quickshell.shellPath("assets/SnapLayouts.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        JsonAdapter {
            id: definitions
            property var layouts: []
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                styleDelay.restart();
                if (!state.available) state.retryBridge();
            }
            else if (event.name === "custom")
                state.consume(event.data);
            else if (event.name === "closewindow" || event.name === "movewindow" || event.name === "movewindowv2") {
                let address = event.data.split(",")[0];
                if (!address.startsWith("0x"))
                    address = "0x" + address;
                state.removeCandidate(address);
            } else if (state.assist && ((event.name === "focusedmon" && event.data.split(",")[0] !== state.assist.monitor) || (event.name === "monitorremoved" && event.data === state.assist.monitor) || (event.name === "workspace" && !state.assist.workspace.startsWith("special:") && event.data !== state.assist.workspace) || (event.name === "activespecial" && state.assist.workspace.startsWith("special:") && event.data.split(",")[0] !== state.assist.workspace)))
                state.dismissAssist();
        }
    }
    Timer {
        id: watchdog
        interval: 1500
        onTriggered: {
            state.shown = false;
            state.selection = null;
            state.drag = null;
        }
    }
    Process {
        id: loader
        command: ["python3", Paths.script("ensure-snap-bridge.py")]
        running: state.enabled
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    state.bridgeStatus = r;
                    state.available = r.ok === true;
                    state.error = r.error || "";
                } catch (e) {
                    state.error = "No se pudo iniciar Snap Layouts.";
                }
                if (state.error)
                    console.warn(state.error);
            }
        }
    }
    Process {
        id: dropper
        command: ["hyprctl", "repl", state.dropCode(state.dropRequest)]
        onExited: Qt.callLater(state.startNativeRequest)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    state.error = result.error || "";
                    if (result.ok && result.context && state.dropRequest.serial === state.serial && !state.drag)
                        state.openAssist(result.context);
                    Hyprland.refreshToplevels();
                    Hyprland.refreshMonitors();
                } catch (e) {
                    state.error = "No se pudo ajustar la ventana.";
                    console.warn(text.trim());
                }
                if (state.error)
                    console.warn(state.error);
            }
        }
    }
    Process {
        id: worker
        command: ["python3", Paths.script("snap-window.py")]
        onExited: Qt.callLater(state.startNativeRequest)
        stdinEnabled: true
        onStarted: write(JSON.stringify(state.pending) + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    state.error = r.error || "";
                    if (r.ok && state.assist && state.pending.serial === state.serial)
                        state.openAssist(r.context);
                    Hyprland.refreshToplevels();
                    Hyprland.refreshMonitors();
                } catch (e) {
                    state.error = "No se pudo ajustar la ventana.";
                }
                if (state.error)
                    console.warn(state.error);
            }
        }
    }
    Process {
        id: nativeWorker
        command: ["python3", Paths.script("snap-window.py")]
        stdinEnabled: true
        onStarted: write(JSON.stringify(state.nativeRequest) + "\n")
        onExited: Qt.callLater(state.startNativeRequest)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    state.error = result.error || "";
                    Hyprland.refreshToplevels();
                } catch (e) {
                    state.error = "No se pudo ajustar la ventana.";
                }
                if (state.error)
                    console.warn(state.error);
            }
        }
    }
    IpcHandler {
        function retry(): void { state.retryBridge(); }
        target: "snap"
        function status(): string {
            return JSON.stringify({
                available: state.available,
                bridge: state.bridgeStatus,
                shown: state.shown,
                monitor: state.monitorName,
                selection: state.selection,
                layouts: state.layouts.map(l => ({name: l.name, sourceIndex: l.sourceIndex})),
                drag: state.drag,
                assist: state.assist ? {
                    monitor: state.assist.monitor,
                    workspace: state.assist.workspace,
                    anchor: state.assist.anchor.address,
                    candidates: state.candidates.length,
                    count: state.zones.length,
                    activeSlot: state.activeSlot,
                    zones: state.zones,
                    placed: (state.assist.fixed || []).map(w => w.address)
                } : null,
                busy: state.busy,
                error: state.error
            });
        }
    }
}
