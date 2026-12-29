pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "ClockFormat.js" as ClockFormat

// User presentation preferences are separate from the desktop's color palette.
Scope {
    id: preferences

    // The gradient is the default. "clear" is what the first "no material" choice was saved as, and the
    // old blurred ones ("standard", "transparent") are the glass now.
    readonly property string barMaterial: ["none", "clear"].includes(snapshot.barMaterial) ? "none" : ["glass", "standard", "transparent"].includes(snapshot.barMaterial) ? "glass" : "gradient"
    readonly property string archLogoMode: snapshot.archLogoMode === "original" ? "original" : "theme"
    readonly property string workspaceNameMode: snapshot.workspaceNameMode === "accent" ? "accent" : "neutral"
    readonly property string barTheme: ["islands", "mix"].includes(snapshot.barTheme) ? snapshot.barTheme : "glass"
    // Skyline draws a plan of each workspace; its number is optional.
    readonly property bool workspaceNameShown: snapshot.workspaceNameShown === true
    readonly property bool workspaceNameBold: snapshot.workspaceNameBold !== false
    readonly property bool workspaceNameItalic: snapshot.workspaceNameItalic === true
    readonly property bool workspaceNameOutline: snapshot.workspaceNameOutline === true
    readonly property string systemStatsMode: ["grouped", "rings"].includes(snapshot.systemStatsMode) ? snapshot.systemStatsMode : "compact"
    // The bar's tray, unfolded or behind its arrow; Deepin's has its own.
    readonly property bool trayExpanded: snapshot.trayExpanded !== false
    readonly property string updatesCountMode: snapshot.updatesCountMode === "sources" ? "sources" : "total"
    readonly property string webSearchEngine: typeof snapshot.webSearchEngine === "string" ? snapshot.webSearchEngine : "g"
    readonly property var clock: ClockFormat.settings(snapshot)
    property string error: ""
    property bool ready: false
    property var snapshot: ({})

    readonly property bool snapFlush: snapshot.snapFlush === true
    function setSnapFlush(enabled) {
        if (!ready || typeof enabled !== "boolean") return;
        snapshot = Object.assign({}, snapshot, {version:1,snapFlush:enabled});
        storage.setText(JSON.stringify(snapshot,null,2));
    }
    // The corners of every window placed with Snap (maximised or in any zone) in the edge-to-edge
    // style: "rounded" or "square". The name dates from when only the full zone had a choice.
    readonly property string snapFullCorners: snapshot.snapFullCorners === "square" ? "square" : "rounded"
    function setSnapFullCorners(mode) {
        if (!ready || !["rounded", "square"].includes(mode)) return;
        snapshot = Object.assign({}, snapshot, {version:1,snapFullCorners:mode});
        storage.setText(JSON.stringify(snapshot,null,2));
    }

    readonly property string desktopStyle: ["bottom","deepin","kali","i3"].includes(snapshot.desktopStyle) ? snapshot.desktopStyle : "current"
    readonly property string desktopPaletteMode: snapshot.desktopPaletteMode === "shared" ? "shared" : "original"
    function setDesktopStyle(style) {
        if (!ready || Theme.busy || !["current","bottom","deepin","kali","i3"].includes(style)) return;
        ControlCenter.finishEditing();
        Theme.run(["desktop-style",style]);
    }
    // The icon family and the accent-following folders belong to the active desktop style.
    function setDesktopIcons(family) {
        if (!ready || Theme.busy || !/^[a-z][a-z-]{0,23}$/.test(family)) return;
        Theme.run(["icons",desktopStyle,"--set",family]);
    }
    function setAdaptiveFolders(enabled) {
        if (!ready || Theme.busy || typeof enabled !== "boolean") return;
        Theme.run(["icons",desktopStyle,"--adaptive",enabled?"on":"off"]);
    }
    function setDesktopPaletteMode(mode) {
        if (!ready || Theme.busy || desktopStyle !== "kali" || !["original","shared"].includes(mode)) return;
        Theme.run(["desktop-style","kali","--palette",mode]);
    }

    function setBarMaterial(mode) {
        if (!ready || !["gradient", "glass", "none"].includes(mode))
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, barMaterial: mode});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setBarTheme(theme) {
        if (!ready || !["glass", "islands", "mix"].includes(theme))
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, barTheme: theme});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setClockOption(key, value) {
        saveClock(ClockFormat.validChange(snapshot, key, value));
    }
    // A whole part of the clock: "weekday", "date" or "time" (ClockFormat.choices).
    function setClockChoice(part, value) {
        saveClock(ClockFormat.choose(snapshot, part, value));
    }
    function resetClock() {
        saveClock(ClockFormat.restored(snapshot));
    }
    function saveClock(next) {
        if (!ready || !next) return;
        error = "";
        snapshot = Object.assign({}, next, {version: 1});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setArchLogoMode(mode) {
        if (!ready || !["original", "theme"].includes(mode))
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {
            version: 1,
            archLogoMode: mode
        });
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setWebSearchEngine(engine) {
        if (!ready || !/^[a-z][a-z0-9]{0,23}$/.test(engine)) return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, webSearchEngine: engine});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setSystemStatsMode(mode) {
        if (!ready || !["compact", "rings", "grouped"].includes(mode)) return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, systemStatsMode: mode});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setTrayExpanded(expanded) {
        if (!ready || typeof expanded !== "boolean")
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, trayExpanded: expanded});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    // The short sound of each step of the volume.
    readonly property bool volumeSound: snapshot.volumeSound !== false
    function setVolumeSound(enabled) {
        if (!ready || typeof enabled !== "boolean") return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, volumeSound: enabled});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    // The strip of workspaces at the side of each monitor (modules/stage). Which monitors show it always
    // and which only from the edge is up to StageLogic while nobody chooses.
    readonly property bool stageEnabled: snapshot.stageEnabled === true
    readonly property var stageModes: snapshot.stageModes && typeof snapshot.stageModes === "object" ? snapshot.stageModes : ({})
    function setStageEnabled(enabled) {
        if (!ready || typeof enabled !== "boolean") return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, stageEnabled: enabled});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }
    function setStageMode(output, mode) {
        if (!ready || !output || !["fixed", "auto", "off"].includes(mode)) return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, stageModes: Object.assign({}, stageModes, {[output]: mode})});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setUpdatesCountMode(mode) {
        if (!ready || !["total", "sources"].includes(mode))
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {version: 1, updatesCountMode: mode});
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setWorkspaceNameMode(mode) {
        if (!ready || !["neutral", "accent"].includes(mode))
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, {
            version: 1,
            workspaceNameMode: mode
        });
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    function setWorkspaceNameStyle(key, value) {
        if (!ready || !["workspaceNameShown", "workspaceNameBold", "workspaceNameItalic", "workspaceNameOutline"].includes(key) || typeof value !== "boolean")
            return;
        error = "";
        const patch = {version: 1};
        patch[key] = value;
        snapshot = Object.assign({}, snapshot, patch);
        storage.setText(JSON.stringify(snapshot, null, 2));
    }

    Component.onCompleted: storage.text()

    FileView {
        id: storage

        blockLoading: true
        path: Paths.appearanceState
        printErrors: false
        watchChanges: true

        onFileChanged: reload()
        onLoadFailed: failure => {
            preferences.ready = failure === FileViewError.FileNotFound;
            if (!preferences.ready)
                preferences.error = "No se pudieron cargar las preferencias visuales.";
        }
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (!value || typeof value !== "object" || Array.isArray(value))
                    throw new Error(Language.t("Preferencias inválidas"));
                preferences.snapshot = value;
                preferences.ready = true;
                preferences.error = "";
            } catch (e) {
                preferences.ready = false;
                preferences.error = "No se pudieron leer las preferencias visuales.";
            }
        }
        onSaveFailed: preferences.error = "No se pudieron guardar las preferencias visuales."
    }
}
