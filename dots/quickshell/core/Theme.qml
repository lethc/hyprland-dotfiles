pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// All interfaces consume one immutable palette snapshot. Applications and the
// scheduler share the same state; the shell never edits another app's config.
Scope {
    id: theme

    readonly property color accent: colors.accent
    readonly property color accentHover: colors.accentHover
    readonly property bool automatic: snapshot.automatic === true
    // The palette follows the wallpaper (theme-manager.py adaptive).
    readonly property bool adaptive: snapshot.adaptive === true
    readonly property string adaptiveId: "wallpaper"
    // Colour alternatives taken from the same wallpaper (Android-like); 0 is automatic.
    readonly property var adaptiveVariants: adaptive && Array.isArray(snapshot.variants) ? snapshot.variants : []
    readonly property int adaptiveVariant: adaptive && Number.isInteger(snapshot.variant) ? snapshot.variant : 0
    // Fixed palettes, without the generated wallpaper one.
    readonly property var palettes: available.filter(profile => profile.id !== adaptiveId)
    readonly property var available: Array.isArray(snapshot.available) ? snapshot.available : []
    readonly property color background: colors.background
    readonly property color blue: colors.blue
    readonly property color border: colors.border
    readonly property bool busy: commandProcess.running
    readonly property var colors: Object.assign({}, defaults, snapshot.colors || {})
    // Card previews read the same palette data as the manager, independently
    // of the currently active colours.
    property var kaliPreview: ({})
    property var iconMap: ({})
    readonly property string iconTheme: snapshot.iconTheme || ""
    // The active desktop style's icon family, its default and the installed choices.
    readonly property string iconFamily: snapshot.iconFamily || ""
    readonly property string iconDefault: snapshot.iconDefault || ""
    readonly property var iconFamilies: Array.isArray(snapshot.iconFamilies) ? snapshot.iconFamilies : []
    readonly property bool adaptiveFolders: snapshot.adaptiveFolders !== false
    readonly property bool usesIconMap: iconTheme.startsWith("Flat-Remix-") || iconTheme.startsWith("Nirvana-")
    function themedIcon(name) {
        if (!usesIconMap || typeof name !== "string") return name;
        const key = name.split("/").pop().replace(/\.(svg|png|xpm|webp)$/i, "");
        return iconMap[key] || name;
    }
    property string commandError: ""
    readonly property color cyan: colors.cyan
    readonly property string dayStart: snapshot.dayStart || "07:00"
    readonly property string dayTheme: snapshot.dayTheme || "rose-dawn"
    readonly property var defaults: ({
            background: "#100f1c",
            surface: "#211e32",
            surfaceAlt: "#191727",
            selection: "#393047",
            border: "#514460",
            activeBorder: "#8277ad",
            inactiveBorder: "#393047",
            text: "#e3e0f0",
            muted: "#aaa3c6",
            accent: "#f26f89",
            accentHover: "#ff9fb3",
            onAccent: "#100f1c",
            red: "#f26f89",
            orange: "#dca078",
            yellow: "#e6c384",
            green: "#adc991",
            cyan: "#8bbab5",
            blue: "#9ab3d5",
            purple: "#8277ad"
        })
    readonly property string displayName: snapshot.name || themeId
    property string error: ""
    readonly property color green: colors.green
    readonly property string home: Quickshell.env("HOME")
    readonly property string managerPath: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/hypr/theme/theme-manager.py"
    readonly property string mode: snapshot.mode || "dark"
    readonly property color muted: colors.muted
    readonly property string nightStart: snapshot.nightStart || "17:00"
    readonly property string nightTheme: snapshot.nightTheme || "rose-midnight"
    readonly property color onAccent: colors.onAccent
    readonly property color orange: colors.orange
    readonly property color pressed: Qt.darker(accent, 1.15)
    readonly property color purple: colors.purple
    readonly property color red: colors.red
    readonly property color selection: colors.selection
    // Small accent details need readable ink when a palette uses a richer selection fill.
    readonly property color selectionInk: contrast(accent, selection) >= 4.5 ? accent : text
    property var snapshot: ({
            id: "rose-midnight",
            name: "Rose Midnight",
            mode: "dark",
            colors: defaults,
            automatic: false,
            available: [
                {
                    id: "rose-midnight",
                    name: "Rose Midnight",
                    mode: "dark"
                },
                {
                    id: "rose-dawn",
                    name: "Rose Dawn",
                    mode: "light"
                },
                {
                    id: "ocean",
                    name: "Ocean",
                    mode: "dark"
                }
            ]
        })
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/hypr-theme/current.json"
    readonly property color surface: colors.surface
    readonly property color surfaceAlt: colors.surfaceAlt
    readonly property color text: colors.text
    readonly property string themeId: snapshot.id || "rose-midnight"
    readonly property color yellow: colors.yellow

    function accept(data) {
        if (!data || typeof data.id !== "string" || !data.colors || typeof data.colors !== "object")
            throw new Error(Language.t("Estado de los colores incompleto"));
        for (const key of Object.keys(defaults))
            if (data.colors[key] !== undefined && !/^#[0-9a-f]{6}$/i.test(data.colors[key]))
                throw new Error(Language.t("Color inválido: ") + key);
        snapshot = data;
    }
    function alpha(value, opacity) {
        return Qt.rgba(value.r, value.g, value.b, opacity);
    }
    function contrast(first, second) {
        const a = luminance(first), b = luminance(second);
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
    }
    function cycle() {
        run(["cycle"]);
    }
    function luminance(value) {
        const linear = channel => channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
        return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b);
    }
    function run(args) {
        if (busy)
            return;
        error = "";
        commandError = "";
        commandProcess.command = ["python3", managerPath].concat(args);
        commandProcess.running = true;
    }
    function setScheduledTheme(mode, id) {
        const profile = available.find(value => value.id === id);
        if (!profile || !["light", "dark"].includes(mode) || profile.mode !== mode) {
            error = Language.tr("Esa paleta no es de ese modo.", "That palette is not for that mode.");
            return;
        }
        run(["schedule", mode === "light" ? "--day-theme" : "--night-theme", id]);
    }
    function setTheme(id) {
        run(["set", id]);
    }
    function setAdaptive(on) {
        run(["adaptive", on ? "on" : "off"]);
    }
    // Light or dark by hand (theme-manager.py mode): keeps adapting to the
    // wallpaper when that is on, else uses the schedule's palette for the mode.
    function setMode(value) {
        run(["mode", value]);
    }
    function toggleMode() {
        run(["mode", "toggle"]);
    }
    function setAdaptiveVariant(index) {
        run(["variant", String(index)]);
    }
        function toggleAdaptive() {
        run(["adaptive", "toggle"]);
    }
    function toggleAutomatic() {
        run(["auto", "toggle"]);
    }

    Component.onCompleted: { state.text(); kaliPreviewData.text(); iconData.text(); }

    FileView {
        id: iconData
        path: theme.statePath.replace(/current\.json$/, "generated/icon-map.json")
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { theme.iconMap = JSON.parse(text()); } catch (error) { theme.iconMap = {}; } }
    }
    FileView {
        id: kaliPreviewData
        path: theme.managerPath.replace(/theme-manager\.py$/, "palettes/kali-dark.json")
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { theme.kaliPreview = JSON.parse(text()).colors || {}; }
            catch (error) { theme.kaliPreview = {}; }
        }
    }
    FileView {
        id: state

        blockLoading: true
        path: theme.statePath
        printErrors: false
        watchChanges: true

        onFileChanged: reload()
        onLoadFailed: failure => {
            if (failure !== FileViewError.FileNotFound)
                theme.error = Language.tr("No se pudieron cargar los colores actuales.", "Could not load the current colours.");
        }
        onLoaded: {
            try {
                theme.accept(JSON.parse(text()));
            } catch (e) {
                theme.error = Language.tr("No se pudieron leer los colores: ", "Could not read the colours: ") + e;
            }
        }
    }
    Process {
        id: commandProcess

        stderr: StdioCollector {
            onStreamFinished: theme.commandError = text.trim()
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (value.colors)
                        theme.accept(value);
                } catch (e) { /* set/auto may return a plain success message. */ }
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0)
                theme.error = theme.commandError || Language.t("No se pudieron aplicar los colores (código ") + exitCode + ").";
            else
                state.reload();
        }
    }
}
