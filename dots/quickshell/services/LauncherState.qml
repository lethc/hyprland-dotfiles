pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "AppIndexLogic.js" as AppIndex

Scope {
    id: state
    readonly property alias universal: universalStore
    UniversalSearchState { id: universalStore }
    readonly property alias emoji: emojiStore
    EmojiState { id: emojiStore }

    readonly property var apps: Applications.values
    property string error: ""
    readonly property var pinnedApps: pins.map(id => apps.find(app => app.id === id)).filter(app => !!app)
    property var pins: ["zen", "foot", "org.kde.dolphin", "google-chrome"]
    // The Apps mode without a query: most used first, or by name.
    property bool alphabetical: false
    property bool ready: false
    property var usage: ({})

    signal applicationLaunched(string appId)

    function isPinned(app) {
        return pins.includes(app.id);
    }
    // command: one of the application's own actions instead of opening it.
    function launch(app, command) {
        if (!app)
            return;
        const counts = Object.assign({}, usage);
        counts[app.id] = (Number(counts[app.id]) || 0) + 1;
        usage = counts;
        save();
        // i3 style: the app's first window takes the next free workspace.
        if (DesktopStyle.i3 && app.command?.length)
            Quickshell.execDetached(["hyprctl", "eval", 'require("config.launch_workspace").expect()']);
        Language.launch(command ? {command: command, workingDirectory: app.workingDirectory} : app);
        if (app.command?.length) applicationLaunched(app.id);
    }
    function setAlphabetical(value) {
        if (alphabetical === value)
            return;
        alphabetical = value;
        save();
    }
    // Every application by name, for the A–Z index.
    function byName() {
        return AppIndex.sorted(apps);
    }
    function results(query) {
        const words = query.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean);
        return apps.filter(app => {
            const haystack = [app.name, app.genericName, app.id, ...(app.keywords || [])].join(" ").toLocaleLowerCase();
            return words.every(word => haystack.includes(word));
        }).sort((a, b) => {
            const q = query.trim().toLocaleLowerCase();
            const start = Number(b.name.toLocaleLowerCase().startsWith(q)) - Number(a.name.toLocaleLowerCase().startsWith(q));
            return start || (Number(usage[b.id]) || 0) - (Number(usage[a.id]) || 0) || a.name.localeCompare(b.name);
        });
    }
    function save() {
        if (ready)
            settings.setText(JSON.stringify({
                pins: pins,
                usage: usage,
                alphabetical: alphabetical
            }, null, 2));
    }
    function togglePin(app) {
        pins = isPinned(app) ? pins.filter(id => id !== app.id) : pins.concat([app.id]);
        save();
    }

    FileView {
        id: settings

        blockLoading: true
        path: Paths.launcherState

        onLoadFailed: {
            state.error = Language.t("No se pudieron cargar las aplicaciones fijadas.");
        }
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (Array.isArray(data.pins))
                    state.pins = data.pins.filter(id => typeof id === "string");
                if (data.usage && typeof data.usage === "object")
                    state.usage = data.usage;
                state.alphabetical = data.alphabetical === true;
                state.ready = true;
            } catch (e) {
                state.error = "No se pudieron leer las aplicaciones fijadas.";
            }
        }
        onSaveFailed: {
            state.error = "No se pudieron guardar las preferencias del lanzador.";
        }
    }
}
