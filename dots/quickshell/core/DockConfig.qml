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
    property string error: ""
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
    property bool ready: false
    readonly property int recentLimit: number("recentLimit", 5, 0, 12)
    readonly property int separatorWidth: number("separatorWidth", 28, 16, 64)
    readonly property int showDelay: number("showDelay", 100, 0, 2000)
    readonly property int spacing: number("spacing", 12, 6, 24)
    property var values: ({})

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

    // Merge only the setting being changed; preserve pins, unrelated options
    // and custom zoom strength. Never save before a successful initial read.
    function update(patch) {
        if (!ready)
            return;
        error = "";
        values = Object.assign({}, values, patch);
        settings.setText(JSON.stringify(values, null, 2) + "\n");
    }

    Component.onCompleted: settings.text()

    FileView {
        id: settings

        blockLoading: true
        path: Paths.dockConfig
        printErrors: false
        watchChanges: true

        onFileChanged: reload()
        onLoadFailed: failure => {
            config.ready = failure === FileViewError.FileNotFound;
            if (!config.ready)
                config.error = "No se pudo cargar config/dock.json.";
        }
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (!value || typeof value !== "object" || Array.isArray(value))
                    throw new Error("Se esperaba un objeto JSON.");
                config.values = value;
                config.ready = true;
                config.error = "";
            } catch (e) {
                config.ready = false;
                config.error = Language.t("Configuración del dock: ") + e;
            }
        }
        onSaveFailed: config.error = "No se pudieron guardar los ajustes del dock."
    }
}
