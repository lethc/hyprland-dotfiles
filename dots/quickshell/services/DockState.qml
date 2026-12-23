pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"
import "DockActions.js" as DockActions
import "DockFocus.js" as DockFocus
import "NativeMinimize.js" as NativeMinimize
import "DockAnimation.js" as DockAnimation

// One shared model for every monitor. No visual objects or focus-based moves.
Scope {
    id: dock

    readonly property bool busy: worker.running || preparing || animationToken !== 0
    property int minimizeSerial: 0
    property bool preparing: false
    property int animationToken: 0
    property string animationOutput: ""
    property string effectId: ""
    property bool finishRequested: false
    property var currentRequest: null
    property string error: ""
    property var excludedRecents: []
    property var folders: ({
            downloads: "",
            trashCount: 0
        })
    required property var launcher
    readonly property var minimizedItems: DockAnimation.orderedThumbnails(
        windows.filter(w => isMinimized(w)).map(w => minimizedItem(w)), Object.keys(origins))
    property bool needsDefaults: false
    property var origins: ({})
    property string payload: ""
    readonly property var pinnedItems: pins.map(id => appItem(id)).filter(Boolean)
    property var pins: []
    property var queue: []
    property bool ready: false
    readonly property var recentItems: {
        const running = windows.map(w => windowAppId(w)).filter(Boolean);
        return [...new Set(recents.concat(running))].filter(id => !pins.includes(id)).map(id => appItem(id)).filter(item => item && !isRecentExcluded(item.appId)).slice(0, DockConfig.recentLimit);
    }
    property var recents: []
    property var windowFocusOrder: []
    readonly property var windows: Hyprland.toplevels.values.filter(w => w.workspace && w.lastIpcObject?.mapped !== false)

    signal prepareMinimize(var window, int token)
    signal minimizeCommitted(int token, bool success)
    signal prepareRestore(var window, var record, int token, var anchor)
    signal restoreCommitted(int token, bool success, var geometry)
    signal applicationLaunched(string appId, string output)
    signal launchpadRequested(string output)
    signal hideRequested
    signal revealRequested

    function acceptResult(result) {
        if (!result.ok) {
            error = result.error || Language.t("No se pudo realizar la acción del dock.");
            return;
        }
        const next = Object.assign({}, origins);
        if (result.action === "minimize" && result.record) {
            delete next[result.address];
            next[result.address] = result.record;
        }
        if (["restore", "close"].includes(result.action))
            delete next[result.address];
        origins = next;
        persist();
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        Hyprland.refreshMonitors();
    }
    function activate(w, anchor) {
        if (!w || !windows.includes(w))
            return;
        if (isMinimized(w)) {
            restore(w, anchor);
            return;
        }
        request({
            action: "activate",
            address: windowAddress(w),
            expectedPid: Number(w.lastIpcObject.pid)
        });
    }
    function activateApp(id, newWindow, anchor) {
        const matches = windowsFor(id);
        if (newWindow || !matches.length) {
            launch(id);
            return;
        }
        activate(DockFocus.choose(matches, Hyprland.activeToplevel, DockConfig.minimizedWorkspace, windowFocusOrder), anchor);
        remember(id);
    }
    function trackWindowFocus(window) {
        const info = window?.lastIpcObject;
        if (!window || !info?.pid || isMinimized(window))
            return;
        const snapshot = {address: windowAddress(window), pid: info.pid, stableId: info.stableId};
        windowFocusOrder = [snapshot].concat(windowFocusOrder.filter(w => w.address !== snapshot.address)).slice(0, 100);
    }
    function appItem(id) {
        const app = findEntry(id);
        const running = windowsFor(app?.id || id);
        if (!app && !running.length)
            return null;
        return {
            kind: "app",
            id: app?.id || id,
            appId: app?.id || id,
            name: app?.name || running[0]?.lastIpcObject?.class || Language.t("Aplicación"),
            icon: app?.icon || "application-x-executable",
            running: running.length > 0,
            active: running.some(w => w === Hyprland.activeToplevel)
        };
    }
    function closeWindow(w) {
        if (w && windows.includes(w))
            request({
                action: "close",
                address: windowAddress(w),
                expectedPid: Number(w.lastIpcObject.pid)
            });
    }
    function desktopEntry(w) {
        const id = w.wayland?.appId || w.lastIpcObject?.class || "";
        // Telegram's media viewer can append an account hash to its Wayland ID.
        const canonical = /^org\.telegram\.desktop(?:\.|$)/i.test(id) ? "org.telegram.desktop" : id;
        return DesktopEntries.heuristicLookup(canonical);
    }
    function findEntry(id) {
        return launcher.apps.find(app => app.id === id) || DesktopEntries.heuristicLookup(id);
    }
    function initialize() {
        if (!needsDefaults || (!launcher.ready && !launcher.error))
            return;
        pins = launcher.pins.slice();
        ready = true;
        needsDefaults = false;
        persist();
    }
    function isRecentExcluded(id) {
        const canonical = findEntry(id)?.id || id;
        return excludedRecents.includes(id) || excludedRecents.includes(canonical);
    }
    function toggleRecentExclusion(id) {
        if (!ready || typeof id !== "string" || !id)
            return;
        const canonical = findEntry(id)?.id || id;
        excludedRecents = isRecentExcluded(id) ? excludedRecents.filter(value => value !== id && value !== canonical) : excludedRecents.concat([canonical]);
        persist();
    }
    function isMinimized(w) {
        return w.workspace?.name === DockConfig.minimizedWorkspace;
    }
    // actionId: one of the actions of its .desktop file, looked up when it is used.
    function launch(id, actionId) {
        const app = findEntry(id);
        const action = actionId ? DockActions.find(app, actionId) : null;
        if (app && (!actionId || action)) {
            remember(app.id);
            launcher.launch(app, action ? DockActions.command(app, action) : undefined);
            // Only this dock-owned launch path requests icon feedback. The
            // launcher's shared signal also covers launches from other UIs.
            if (app.command?.length)
                dock.applicationLaunched(app.id, Hyprland.focusedMonitor?.name || "");
        }
    }
    function openFile(id, path) {
        const app = findEntry(id);
        if (!app)
            return;
        remember(app.id);
        Language.execDetached(["gtk-launch", app.id, path]);
    }
    function minimizedItem(w) {
        return {
            kind: "minimized",
            id: "window:" + windowAddress(w),
            appId: desktopEntry(w)?.id || "",
            name: w.title || desktopEntry(w)?.name || "Ventana minimizada",
            icon: desktopEntry(w)?.icon || w.lastIpcObject.class || "application-x-executable",
            captureSource: w.wayland || null,
            address: windowAddress(w),
            pid: Number(w.lastIpcObject.pid),
            running: true
        };
    }
    function minimize(w) {
        if (w && windows.includes(w) && !isMinimized(w))
            request({
                action: "minimize",
                address: windowAddress(w),
                expectedPid: Number(w.lastIpcObject.pid)
            });
    }
    function nativeMinimize(data) {
        const value = NativeMinimize.request(data);
        if (!value)
            return;
        const window = windows.find(w => windowAddress(w) === value.address);
        if (window && NativeMinimize.matches(window.lastIpcObject, value) && isMinimized(window))
            return;
        // Toplevel snapshots may lag a close/open with a reused address.
        // The worker validates the request against fresh IPC and Lua state;
        // stale UI metadata must not discard a legitimate native request.
        const duplicate = request => NativeMinimize.sameRequest(request, value);
        if ((busy && duplicate(currentRequest)) || queue.some(duplicate))
            return;
        request(value);
    }
    function movePin(id, beforeId) {
        if (id === beforeId || !pins.includes(id) || !pins.includes(beforeId))
            return;
        const next = pins.filter(value => value !== id);
        next.splice(next.indexOf(beforeId), 0, id);
        pins = next;
        persist();
    }
    function openFolder(which) {
        if (["home", "desktop", "downloads", "documents", "pictures", "music", "videos", "templates", "public", "trash"].includes(which))
            Language.execDetached({command: ["python3", Paths.script("dock-system.py"), which], environment: Language.environment});
    }
    function persist() {
        if (ready)
            saved.setText(JSON.stringify({
                version: 1,
                pins: pins,
                recents: recents,
                excludedRecents: excludedRecents,
                origins: origins
            }, null, 2));
    }
    function pin(id) {
        const app = findEntry(id);
        if (app && !pins.includes(app.id)) {
            pins = pins.concat([app.id]);
            persist();
        }
    }
    function remember(id) {
        if (!id || !ready)
            return;
        const next = [id].concat(recents.filter(value => value !== id)).slice(0, 30);
        if (JSON.stringify(next) !== JSON.stringify(recents)) {
            recents = next;
            persist();
        }
    }
    function request(value) {
        if (value.action === "minimize" && !ready) {
            error = "No se puede minimizar hasta cargar el estado del dock.";
            return;
        }
        if (queue.length >= 20)
            return;
        queue = queue.concat([value]);
        startNext();
    }
    function restore(w, anchor) {
        if (!w || !windows.includes(w) || !isMinimized(w))
            return;
        const address = windowAddress(w);
        const savedOrigin = origins[address];
        const record = savedOrigin && savedOrigin.pid === Number(w.lastIpcObject.pid) ? savedOrigin : null;
        request({
            action: "restore",
            address: address,
            expectedPid: Number(w.lastIpcObject.pid),
            record: record,
            anchor: anchor || null
        });
    }
    function restoreAddress(address, anchor) {
        const w = windows.find(value => windowAddress(value) === address || value.address === address);
        if (w)
            restore(w, anchor);
    }
    function startNext() {
        if (busy || !queue.length)
            return;
        animationOutput = "";
        effectId = "";
        finishRequested = false;
        currentRequest = queue[0];
        queue = queue.slice(1);
        if (currentRequest.action === "minimize") {
            const w = currentRequest.active ? Hyprland.activeToplevel : windows.find(w => windowAddress(w) === currentRequest.address);
            if (w && !isMinimized(w) && w.wayland && (!currentRequest.expectedPid || currentRequest.expectedPid === Number(w.lastIpcObject.pid))
                && (currentRequest.expectedStableId === undefined || NativeMinimize.matches(w.lastIpcObject, currentRequest))) {
                currentRequest = Object.assign({}, currentRequest, {active: false, address: windowAddress(w), expectedPid: Number(w.lastIpcObject.pid)});
                preparing = true;
                ++minimizeSerial;
                preparationFallback.restart();
                prepareMinimize(w, minimizeSerial);
                return;
            }
        }
        if (currentRequest.action === "restore") {
            const w = windows.find(w => windowAddress(w) === currentRequest.address);
            if (w && isMinimized(w) && w.wayland && currentRequest.expectedPid === Number(w.lastIpcObject.pid)) {
                preparing = true;
                ++minimizeSerial;
                preparationFallback.restart();
                prepareRestore(w, currentRequest.record, minimizeSerial, currentRequest.anchor);
                return;
            }
        }
        runWorker();
    }
    function claimAnimation(token, output) {
        if (!preparing || token !== minimizeSerial || animationOutput)
            return false;
        animationOutput = output;
        return true;
    }
    function runWorker() {
        payload = JSON.stringify(currentRequest) + "\n";
        error = "";
        worker.running = true;
    }
    function runPrepared(token, animate) {
        if (!preparing || token !== minimizeSerial)
            return;
        preparationFallback.stop();
        animationToken = animate ? token : 0;
        if (!animate)
            animationOutput = "";
        currentRequest = Object.assign({}, currentRequest, {animated: animate, animationOutput: animate ? animationOutput : ""});
        preparing = false;
        if (animate)
            animationWatchdog.restart();
        runWorker();
    }
    function finishAnimation(token) {
        if (animationToken !== token)
            return;
        finishRequested = true;
        completeAnimation();
    }
    function completeAnimation() {
        if (!finishRequested || worker.running)
            return;
        if (effectId && currentRequest.action !== "finishAnimation") {
            currentRequest = Object.assign({}, currentRequest, {action: "finishAnimation", effectId: effectId});
            runWorker();
            return;
        }
        animationWatchdog.stop();
        finishRequested = false;
        effectId = "";
        animationOutput = "";
        animationToken = 0;
        Qt.callLater(startNext);
    }
    Timer {
        id: preparationFallback
        interval: 250
        onTriggered: dock.runPrepared(dock.minimizeSerial, false)
    }
    Timer {
        id: animationWatchdog
        interval: 1600
        onTriggered: dock.finishAnimation(dock.animationToken)
    }
    function unpin(id) {
        pins = pins.filter(value => value !== id);
        persist();
    }
    function windowAddress(w) {
        return w.address.startsWith("0x") ? w.address : "0x" + w.address;
    }
    function windowAppId(w) {
        return desktopEntry(w)?.id || "class:" + (w.wayland?.appId || w.lastIpcObject?.class || windowAddress(w));
    }
    function windowsFor(id) {
        return windows.filter(w => windowAppId(w) === id);
    }

    Component.onCompleted: saved.text()

    Connections {
        function onErrorChanged() {
            dock.initialize();
        }
        function onReadyChanged() {
            dock.initialize();
        }

        function onApplicationLaunched(appId) {
            dock.remember(appId);
        }
        target: dock.launcher
    }
    Connections {
        function onActiveToplevelChanged() {
            dock.trackWindowFocus(Hyprland.activeToplevel);
            recentTimer.restart();
        }
        function onRawEvent(event) {
            if (event.name === "custom")
                dock.nativeMinimize(event.data);
            // Fullscreen changes do not necessarily change the active window.
            if (event.name === "fullscreen")
                Hyprland.refreshToplevels();
            if (event.name === "closewindow") {
                const address = event.data.startsWith("0x") ? event.data : "0x" + event.data;
                dock.windowFocusOrder = dock.windowFocusOrder.filter(w => w.address !== address);
                if (dock.origins[address]) {
                    const next = Object.assign({}, dock.origins);
                    delete next[address];
                    dock.origins = next;
                    dock.persist();
                }
            }
        }

        target: Hyprland
    }
    Timer {
        id: recentTimer

        interval: 120

        onTriggered: {
            const active = Hyprland.activeToplevel;
            if (active && !dock.isMinimized(active)) {
                dock.trackWindowFocus(active);
                dock.remember(dock.windowAppId(active));
                Hyprland.refreshToplevels();
            }
        }
    }
    FileView {
        id: saved

        atomicWrites: true
        blockLoading: true
        blockWrites: true
        path: Paths.dockState
        printErrors: false

        onLoadFailed: failure => {
            if (failure === FileViewError.FileNotFound) {
                dock.needsDefaults = true;
                dock.initialize();
            } else
                dock.error = "No se pudo cargar state/dock-state.json.";
        }
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (value.version !== 1 || !Array.isArray(value.pins) || !Array.isArray(value.recents) || !value.origins || typeof value.origins !== "object" || Array.isArray(value.origins))
                    throw new Error(Language.t("Formato no válido."));
                if (value.excludedRecents !== undefined && !Array.isArray(value.excludedRecents))
                    throw new Error(Language.t("Lista de exclusiones no válida."));
                dock.excludedRecents = [...new Set((value.excludedRecents || []).filter(id => typeof id === "string"))];
                dock.pins = [...new Set(value.pins.filter(id => typeof id === "string"))];
                dock.recents = [...new Set(value.recents.filter(id => typeof id === "string"))].slice(0, 30);
                dock.origins = value.origins;
                dock.ready = true;
            } catch (e) {
                dock.error = Language.t("No se pudo leer el estado del dock; se conservó el archivo: ") + e;
            }
        }
        onSaveFailed: dock.error = "No se pudo guardar el estado del dock."
    }
    Process {
        id: worker

        command: ["python3", Paths.script("dock-window.py")]
        stdinEnabled: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    dock.acceptResult(result);
                    if (dock.animationToken) {
                        if (dock.currentRequest.action === "finishAnimation") {
                            dock.effectId = "";
                            dock.finishRequested = true;
                        } else {
                            dock.effectId = result.effectId || "";
                            if (dock.currentRequest.action === "restore")
                                dock.restoreCommitted(dock.animationToken, !!result.ok, result.geometry || null);
                            else
                                dock.minimizeCommitted(dock.animationToken, !!result.ok && !!result.record);
                        }
                    }
                } catch (e) {
                    dock.error = Language.t("Respuesta inválida del control de ventanas.");
                    if (dock.animationToken)
                        dock.finishAnimation(dock.animationToken);
                }
            }
        }

        onExited: (code, status) => {
            if ((code !== 0 || status !== 0) && !dock.error)
                dock.error = "El control de ventanas no pudo ejecutarse.";
            if ((code !== 0 || status !== 0) && dock.animationToken)
                dock.finishAnimation(dock.animationToken);
            Qt.callLater(() => {
                dock.completeAnimation();
                dock.startNext();
            });
        }
        onStarted: write(dock.payload)
    }
    Process {
        id: folderProbe

        command: ["python3", Paths.script("dock-system.py"), "status"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dock.folders = JSON.parse(text);
                } catch (e) { /* Keep the last successful folder metadata. */ }
            }
        }
    }
    Timer {
        interval: 10000
        repeat: true
        running: true

        onTriggered: if (!folderProbe.running)
            folderProbe.running = true
    }
    IpcHandler {
        function hide(): void {
            dock.hideRequested();
        }
        function minimizeActive(): void {
            dock.request({
                action: "minimize",
                active: true
            });
        }
        function restore(address: string): void {
            dock.restoreAddress(address);
        }
        function reveal(): void {
            dock.revealRequested();
        }
        function status(): string {
            return JSON.stringify({
                ready: dock.ready,
                error: dock.error || DockConfig.error,
                busy: dock.busy,
                minimizing: dock.animationToken !== 0,
                animationOutput: dock.animationOutput,
                animationAction: dock.animationToken ? dock.currentRequest?.action || "" : "",
                preparing: dock.preparing,
                position: DockConfig.position,
                autoHide: DockConfig.autoHide,
                iconSize: DockConfig.iconSize,
                pins: dock.pins,
                recent: dock.recents,
                excludedRecents: dock.excludedRecents,
                minimized: dock.minimizedItems.map(item => ({
                            address: item.address,
                            appId: item.appId
                        }))
            });
        }

        target: "dock"
    }
}
