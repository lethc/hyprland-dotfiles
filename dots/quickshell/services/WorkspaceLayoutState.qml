pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"

Scope {
    id: state
    required property var barWindow
    property var choices: ({})
    property var request: null
    property string error: ""
    readonly property bool busy: worker.running
    readonly property string workspaceName: barWindow.taskWorkspaceName
    readonly property var workspace: {
        const active = barWindow.monitor?.activeWorkspace;
        if (active?.name === workspaceName)
            return active;
        return Hyprland.workspaces.values.find(w => w.name === workspaceName && w.monitor?.name === barWindow.screen.name);
    }
    readonly property string workspaceAddress: workspace?.address || ""
    readonly property string contextKey: keyOf(workspace, workspaceName)
    readonly property string mode: modeOf(workspace)
    readonly property var layouts: [
        {id: "auto", name: Language.tr("Flotante (cascada)", "Floating (cascade)"), shortName: Language.tr("Libre", "Free"), icon: "filter_none", detail: Language.tr("Ventanas escalonadas y Snap manual", "Cascaded windows and manual Snap")},
        {id: "dwindle", name: "Dwindle", shortName: "Dwindle", icon: "view_quilt", detail: "Mosaico con divisiones sucesivas"},
        {id: "scrolling", name: "Scrolling", shortName: "Scroll", icon: "view_carousel", detail: "Columnas con desplazamiento"},
        {id: "master", name: "Master", shortName: "Master", icon: "view_sidebar", detail: "Ventana principal y secundarias"},
        {id: "monocle", name: "Monocle", shortName: "Monocle", icon: "crop_square", detail: "Una ventana visible cada vez"}
    ]
    readonly property var selected: layouts.find(layout => layout.id === mode) || layouts[0]

    function keyOf(space, name) {
        return barWindow.screen.name + ":" + (space?.address || "") + ":" + name;
    }
    // Without tiled windows or a choice, a workspace uses the default from Settings.
    function modeOf(space) {
        const tiled = space?.toplevels.values.some(window => {
            const client = window.lastIpcObject;
            return client?.mapped && client.floating === false;
        }) ?? false;
        return tiled ? space.lastIpcObject?.tiledLayout || "dwindle" : choices[keyOf(space, space?.name ?? workspaceName)] || HyprSettings.effectiveLayout;
    }
    // The layout of any workspace of this screen, by its name.
    function layoutOf(name) {
        const space = name === workspaceName ? workspace : Hyprland.workspaces.values.find(w => w.name === name && w.monitor?.name === barWindow.screen.name);
        return layouts.find(layout => layout.id === modeOf(space)) || layouts[0];
    }
    onContextKeyChanged: error = ""

    function refresh() {
        Hyprland.refreshWorkspaces();
        Hyprland.refreshToplevels();
    }

    function choose(mode) {
        if (busy || !workspaceAddress || !layouts.some(layout => layout.id === mode))
            return;
        error = "";
        request = {action: "set", mode: mode, monitor: barWindow.screen.name, workspace: workspaceName, workspaceAddress: workspaceAddress, key: contextKey};
        worker.running = true;
    }
    Process {
        id: worker
        command: ["python3", Paths.script("workspace-layout.py")]
        stdinEnabled: true
        onStarted: write(JSON.stringify(state.request) + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.ok) {
                        state.choices = Object.assign({}, state.choices, {[state.request.key]: result.mode});
                        state.refresh();
                    } else if (state.request.key === state.contextKey) {
                        state.error = result.error || Language.t("No se pudo cambiar el layout.");
                    }
                } catch (error) {
                    if (state.request.key === state.contextKey)
                        state.error = Language.t("No se pudo cambiar el layout.");
                }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                state.choices = ({});
        }
    }
}
