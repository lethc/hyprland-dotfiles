pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "HyprSettingsLogic.js" as Logic

// Hyprland options and display modes chosen in the Settings window. Choices
// are saved to state/hyprland.json, which config/user_settings.lua applies at
// startup, and are applied live through `hyprctl eval`.
Scope {
    id: hypr

    property var schema: ({options: []})
    property var saved: ({version: 1, options: {}, monitors: {}})
    readonly property bool gestureBusy: gestureWriter.running
    property var pendingGesture: null
    property var live: ({})
    property var monitors: []
    property bool loaded: false
    property bool stateReady: false
    property string error: ""
    readonly property bool ready: stateReady && schema.options.length > 0
    // Display changes wait for confirmation, then revert on their own.
    property var pendingMonitor: null
    property int revertSeconds: 0

    // Layout for workspaces without an explicit choice ("auto" = floating
    // cascade, "beside" = the same next to the desktop widgets); read by config/window_actions.lua.
    readonly property var workspaceLayoutIds: ["auto", "beside", "dwindle", "scrolling", "master", "monocle"]
    readonly property string defaultLayout: workspaceLayoutIds.includes(saved.workspaceLayout) ? saved.workspaceLayout : "auto"
    // What workspaces really use: the i3 style tiles instead of floating
    // (see effective_layout in config/user_settings.lua).
    readonly property string effectiveLayout: defaultLayout === "auto" && AppearanceSettings.desktopStyle === "i3" ? "dwindle" : defaultLayout
    function setDefaultLayout(mode) {
        if (!stateReady || !workspaceLayoutIds.includes(mode))
            return;
        write(Object.assign({}, saved, {workspaceLayout: mode}));
        apply("require(\"config.window_actions\").set_default_layout(\"" + mode + "\")");
    }

    // Title-bar buttons: the stock hyprbars shows every glyph while the pointer
    // is over any button; the patched copy shows only the hovered one.
    // theme/ensure-hyprbars-hover.py loads whichever copy the saved choice names.
    // The glossy patch gives the buttons a shadow, gradient and ring.
    readonly property bool hyprbarIndividualHover: saved.hyprbarsIndividualHover === true
    readonly property bool hyprbarGlossy: saved.hyprbarsGlossyButtons === true
    readonly property bool hyprbarBusy: hyprbarSwitcher.running
    property string hyprbarPending: ""
    function setHyprbarOption(key, on) {
        if (!stateReady || hyprbarBusy || !["hyprbarsIndividualHover", "hyprbarsGlossyButtons"].includes(key) || on === (saved[key] === true))
            return;
        error = "";
        hyprbarPending = key;
        write(Object.assign({}, saved, {[key]: on}));
        hyprbarSwitcher.running = true;
    }

    // Which edge of a window's title bar holds the close, minimize and maximize buttons:
    // "right" (minimize, maximize, close; the default) or "left" (close, minimize, maximize).
    // theme/window_buttons_side.py applies it to Hyprbars, GTK and, at its next start, Zen.
    readonly property string windowButtonsSide: saved.windowButtonsSide === "left" ? "left" : "right"
    function setWindowButtonsSide(side) {
        if (!stateReady || !["left", "right"].includes(side) || side === windowButtonsSide)
            return;
        error = "";
        write(Object.assign({}, saved, {windowButtonsSide: side}));
        sideApplier.running = true;
    }

    function option(key) {
        return Logic.option(schema, key);
    }
    function defaultFor(key) {
        if (key === "decoration.rounding" && AppearanceSettings.desktopStyle === "kali")
            return 6;
        if (key === "decoration.rounding" && AppearanceSettings.desktopStyle === "i3")
            return 0;
        return option(key)?.default;
    }
    // Rows for options this Hyprland does not report stay hidden.
    function supported(key) {
        return !!option(key) && (!loaded || live[key] !== undefined);
    }
    function value(key) {
        return Logic.current(option(key), saved.options, live, defaultFor(key));
    }
    function changed(key) {
        return saved.options && Object.prototype.hasOwnProperty.call(saved.options, key);
    }
    function refresh() {
        if (!reader.running)
            reader.running = true;
    }
    function write(next) {
        saved = next;
        storage.setText(JSON.stringify(next, null, 2) + "\n");
    }
    function apply(lua) {
        if (lua)
            Quickshell.execDetached(["hyprctl", "eval", lua]);
    }
    function set(key, raw) {
        const opt = option(key);
        const value = Logic.validate(opt, raw);
        if (!ready || value === undefined)
            return false;
        const options = Object.assign({}, saved.options, {[key]: value});
        write(Object.assign({}, saved, {options}));
        apply(Logic.configLua(key, value));
        live = Object.assign({}, live, {[key]: value});
        return true;
    }
    function reset(key) {
        if (!ready || !changed(key))
            return;
        const options = Object.assign({}, saved.options);
        delete options[key];
        write(Object.assign({}, saved, {options}));
        const fallback = defaultFor(key);
        apply(Logic.configLua(key, fallback));
        live = Object.assign({}, live, {[key]: fallback});
    }

    function setGesture(key, action, fallback) {
        if (!ready || gestureBusy || !/^[a-z_]+$/.test(key) || !/^[a-z_]+$/.test(action))
            return;
        const stored = saved.gestureActions?.[key] ?? fallback;
        if (stored === action)
            return;
        error = "";
        pendingGesture = {key, action, fallback};
        gestureWriter.command = ["hyprctl", "eval", 'require("config.gestures").set('
            + JSON.stringify(key) + ", " + JSON.stringify(action) + ")"];
        gestureWriter.running = true;
    }

    // Display: apply now, keep only after confirmation.
    function changeMonitor(name, patch) {
        const monitor = monitors.find(m => m.name === name);
        if (!ready || !monitor)
            return;
        if (pendingMonitor)
            revertMonitor();
        const spec = Logic.monitorSpec(monitor, patch);
        const previous = Logic.monitorSpec(monitor, {});
        pendingMonitor = {name, patch, previous};
        apply(Logic.monitorLua(spec));
        revertSeconds = 15;
        countdown.restart();
        refreshLater.restart();
    }
    function keepMonitor() {
        if (!pendingMonitor)
            return;
        const p = pendingMonitor;
        const monitorsState = Object.assign({}, saved.monitors);
        monitorsState[p.name] = Object.assign({}, monitorsState[p.name], p.patch);
        write(Object.assign({}, saved, {monitors: monitorsState}));
        pendingMonitor = null;
        countdown.stop();
    }
    function revertMonitor() {
        if (!pendingMonitor)
            return;
        apply(Logic.monitorLua(pendingMonitor.previous));
        pendingMonitor = null;
        countdown.stop();
        refreshLater.restart();
    }
    function resetMonitor(name) {
        if (!saved.monitors || !saved.monitors[name])
            return;
        const monitorsState = Object.assign({}, saved.monitors);
        delete monitorsState[name];
        write(Object.assign({}, saved, {monitors: monitorsState}));
    }

    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            hypr.revertSeconds -= 1;
            if (hypr.revertSeconds <= 0)
                hypr.revertMonitor();
        }
    }
    Timer {
        id: refreshLater
        interval: 700
        onTriggered: hypr.refresh()
    }

    Process {
        id: hyprbarSwitcher
        command: ["python3", (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/theme/ensure-hyprbars-hover.py"]
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && exitStatus === 0)
                return;
            // Keep the saved choice equal to what is really loaded.
            hypr.write(Object.assign({}, hypr.saved, {[hypr.hyprbarPending]: !(hypr.saved[hypr.hyprbarPending] === true)}));
            hypr.error = Language.tr("No se pudo cambiar el plugin de la barra de título.", "Could not switch the title-bar plugin.");
        }
    }

    Process {
        id: sideApplier
        command: ["python3", (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/theme/window_buttons_side.py"]
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0)
                hypr.error = Language.tr("No se pudo mover los botones de la ventana.", "Could not move the window buttons.");
        }
    }

    Process {
        id: gestureWriter
        stdout: StdioCollector { id: gestureReply }
        onExited: (exitCode, exitStatus) => {
            const change = hypr.pendingGesture;
            hypr.pendingGesture = null;
            if (exitCode !== 0 || exitStatus !== 0 || gestureReply.text.trim() !== "ok") {
                hypr.error = Language.tr("No se pudo aplicar la acción del gesto.", "Could not apply the gesture action.");
                return;
            }
            const gestureActions = Object.assign({}, hypr.saved.gestureActions);
            if (change.action === change.fallback)
                delete gestureActions[change.key];
            else
                gestureActions[change.key] = change.action;
            hypr.write(Object.assign({}, hypr.saved, {gestureActions}));
        }
    }

    Process {
        id: reader
        command: ["python3", Quickshell.shellPath("scripts/hypr_settings.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    hypr.live = data.options || {};
                    hypr.monitors = data.monitors || [];
                    hypr.loaded = true;
                } catch (e) {
                    hypr.error = Language.tr("No se pudo leer la configuración de Hyprland.", "Could not read the Hyprland settings.");
                }
            }
        }
    }
    FileView {
        id: schemaFile
        path: Quickshell.shellPath("config/hypr-options.json")
        blockLoading: true
        printErrors: false
        // Re-read when edited, so a briefly broken file does not stick.
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                hypr.schema = JSON.parse(text());
                hypr.error = "";
            } catch (e) {
                hypr.error = Language.tr("Esquema de opciones de Hyprland inválido.", "Invalid Hyprland options schema.");
            }
        }
    }
    FileView {
        id: storage
        path: Quickshell.shellPath("state/hyprland.json")
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoadFailed: failure => {
            hypr.stateReady = failure === FileViewError.FileNotFound;
            if (!hypr.stateReady)
                hypr.error = Language.tr("No se pudieron cargar los ajustes de Hyprland.", "Could not load the Hyprland settings.");
        }
        onLoaded: {
            try {
                const data = JSON.parse(text());
                hypr.saved = {
                    version: 1,
                    options: data.options && typeof data.options === "object" ? data.options : {},
                    monitors: data.monitors && typeof data.monitors === "object" ? data.monitors : {},
                    gestureActions: data.gestureActions && typeof data.gestureActions === "object" ? data.gestureActions : {},
                    workspaceLayout: typeof data.workspaceLayout === "string" ? data.workspaceLayout : "auto",
                    hyprbarsIndividualHover: data.hyprbarsIndividualHover === true,
                    hyprbarsGlossyButtons: data.hyprbarsGlossyButtons === true,
                    windowButtonsSide: data.windowButtonsSide === "left" ? "left" : "right"
                };
                hypr.stateReady = true;
            } catch (e) {
                hypr.stateReady = false;
                hypr.error = Language.tr("hyprland.json no es válido; se conservó el archivo.", "hyprland.json is invalid; the file was kept.");
            }
        }
    }
    Component.onCompleted: {
        schemaFile.text();
        storage.text();
    }
}
