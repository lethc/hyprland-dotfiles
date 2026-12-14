pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: config

    readonly property int animationDuration: number("animationDuration", 180, 0, 1000)
    readonly property bool autoHide: values.autoHide !== false
    readonly property int edgeSize: number("edgeSize", 2, 1, 8)
    readonly property bool enabled: values.enabled !== false
    property string defaultsError: ""
    property string settingsError: ""
    property string saveError: ""
    readonly property string error: defaultsError || settingsError || saveError
    readonly property int hideDelay: number("hideDelay", 650, 100, 5000)
    readonly property bool horizontal: position === "bottom"
    readonly property int iconSize: number("iconSize", 48, 24, 80)
    readonly property real magnification: magnificationEnabled ? number("magnification", 1.45, 1, 1.8) : 1
    readonly property bool magnificationEnabled: values.magnificationEnabled !== false && number("magnification", 1.45, 1, 1.8) > 1
    readonly property int margin: number("margin", 10, 0, 32)
    readonly property int maxMinimized: number("maxMinimized", 8, 1, 20)
    readonly property string minimizedWorkspace: "special:quickshell-dock"
    readonly property string monitor: typeof values.monitor === "string" ? values.monitor : "all"
    readonly property int padding: number("padding", 10, 6, 24)
    readonly property string position: ["bottom", "left", "right"].includes(values.position) ? values.position : "bottom"
    readonly property int radius: number("radius", 24, 0, 40)
    property bool defaultsReady: false
    property bool settingsReady: false
    readonly property bool ready: defaultsReady && settingsReady
    readonly property int recentLimit: number("recentLimit", 5, 0, 12)
    readonly property int separatorWidth: number("separatorWidth", 28, 16, 64)
    readonly property int showDelay: number("showDelay", 100, 0, 2000)
    readonly property int spacing: number("spacing", 12, 6, 24)
    // The folder stack next to the Trash (macOS "Stacks").
    readonly property string stackDisplay: choice("stackDisplay", ["folder", "stack"], "stack")
    readonly property string stackFolder: choice("stackFolder", ["downloads", "home", "desktop", "documents", "pictures", "music", "videos", "templates", "public"], "downloads")
    readonly property string stackSort: choice("stackSort", ["name", "added", "modified", "created", "kind"], "added")
    readonly property string stackView: choice("stackView", ["fan", "grid", "list", "auto"], "fan")
    property var defaults: ({})
    property var preferences: ({})
    readonly property var values: Object.assign({}, defaults, preferences)

    function choice(key, allowed, fallback) {
        return allowed.includes(values[key]) ? values[key] : fallback;
    }
    // key: "display", "folder", "sort" or "view".
    function setStack(key, value) {
        const patch = {};
        patch["stack" + key.charAt(0).toUpperCase() + key.slice(1)] = value;
        update(patch);
    }
    function number(key, fallback, minimum, maximum) {
        const value = values[key];
        return typeof value === "number" && Number.isFinite(value) ? Math.max(minimum, Math.min(maximum, value)) : fallback;
    }
    function setAutoHide(enabled) {
        update({
            autoHide: !!enabled
        });
    }
    function setMagnificationEnabled(enabled) {
        const patch = {
            magnificationEnabled: !!enabled
        };
        if (enabled && number("magnification", 1.45, 1, 1.8) <= 1)
            patch.magnification = 1.45;
        update(patch);
    }
    function setPosition(position) {
        if (["bottom", "left", "right"].includes(position))
            update({
                position: position
            });
    }

    // Save only personal overrides. Bundled defaults are always read-only.
    function update(patch) {
        if (!ready)
            return;
        saveError = "";
        preferences = Object.assign({}, preferences, patch);
        settings.setText(JSON.stringify(preferences, null, 2) + "\n");
    }
    function parse(text) {
        const value = JSON.parse(text);
        if (!value || typeof value !== "object" || Array.isArray(value))
            throw new Error("Se esperaba un objeto JSON.");
        return value;
    }
    Component.onCompleted: {
        defaultsFile.text();
        settings.text();
    }
    FileView {
        id: defaultsFile
        blockLoading: true
        path: Paths.dockDefaults
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: {
            config.defaultsReady = false;
            config.defaultsError = Language.tr("No se pudieron cargar los valores predeterminados del dock.", "Could not load dock defaults.");
        }
        onLoaded: {
            try {
                config.defaults = config.parse(text());
                config.defaultsReady = true;
                config.defaultsError = "";
            } catch (e) {
                config.defaultsReady = false;
                config.defaultsError = Language.t("Configuración del dock: ") + e;
            }
        }
    }
    FileView {
        id: settings
        blockLoading: true
        atomicWrites: true
        path: Paths.dockConfig
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: failure => {
            config.settingsReady = failure === FileViewError.FileNotFound;
            if (config.settingsReady) {
                config.preferences = {};
                config.settingsError = "";
            } else
                config.settingsError = Language.tr("No se pudieron cargar los ajustes personales del dock.", "Could not load personal dock settings.");
        }
        onLoaded: {
            try {
                config.preferences = config.parse(text());
                config.settingsReady = true;
                config.settingsError = "";
            } catch (e) {
                config.settingsReady = false;
                config.settingsError = Language.t("Configuración del dock: ") + e;
            }
        }
        onSaveFailed: config.saveError = Language.tr("No se pudieron guardar los ajustes del dock.", "Could not save dock settings.")
    }
}
