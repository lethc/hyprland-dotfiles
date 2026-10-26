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
    property bool refreshPending: false
    readonly property bool busy: worker.running
    readonly property string workspaceName: barWindow.taskWorkspaceName
    readonly property var workspace: Hyprland.workspaces.values.find(w => w.name === workspaceName && w.monitor?.name === barWindow.screen.name)
    readonly property string contextKey: barWindow.screen.name + ":" + (workspace?.id ?? "") + ":" + workspaceName
    readonly property string mode: choices[contextKey] || "auto"
    readonly property var layouts: [
        {id: "auto", name: Language.tr("Flotante (cascada)", "Floating (cascade)"), shortName: Language.tr("Libre", "Free"), icon: "filter_none", detail: Language.tr("Ventanas escalonadas y Snap manual", "Cascaded windows and manual Snap")},
        {id: "dwindle", name: "Dwindle", shortName: "Dwindle", icon: "view_quilt", detail: "Mosaico con divisiones sucesivas"},
        {id: "scrolling", name: "Scrolling", shortName: "Scroll", icon: "view_carousel", detail: "Columnas con desplazamiento"},
        {id: "master", name: "Master", shortName: "Master", icon: "view_sidebar", detail: "Ventana principal y secundarias"},
        {id: "monocle", name: "Monocle", shortName: "Monocle", icon: "crop_square", detail: "Una ventana visible cada vez"}
    ]
    readonly property var selected: layouts.find(layout => layout.id === mode) || layouts[0]
    onContextKeyChanged: { error = ""; refreshDelay.restart(); }
    Timer { id: refreshDelay; interval: 40; onTriggered: state.refresh() }
    function refresh() {
        if (!workspace)
            return;
        if (busy) { refreshPending = true; return; }
        request = {action: "status", monitor: barWindow.screen.name, workspace: workspaceName, workspaceId: workspace.id, key: contextKey};
        worker.running = true;
    }
    function choose(mode) {
        if (busy || !workspace || !layouts.some(layout => layout.id === mode))
            return;
        error = "";
        request = {action: "set", mode: mode, monitor: barWindow.screen.name, workspace: workspaceName, workspaceId: workspace.id, key: contextKey};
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
                        const next = Object.assign({}, state.choices);
                        if (state.request.action !== "status" || result.hasTiled || !next[state.request.key])
                            next[state.request.key] = result.mode;
                        state.choices = next;
                        if (state.request.action !== "status") {
                        Hyprland.refreshToplevels();
                        Hyprland.refreshMonitors();
                        if (typeof Hyprland.refreshWorkspaces === "function") Hyprland.refreshWorkspaces();
                        }
                    } else if (state.request.key === state.contextKey)
                        state.error = result.error || "No se pudo cambiar el layout.";
                } catch (error) {
                    state.error = "No se pudo cambiar el layout.";
                }
                if (state.refreshPending || state.request.key !== state.contextKey) {
                    state.refreshPending = false;
                    refreshDelay.restart();
                }
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                { state.choices = ({}); refreshDelay.restart(); }
        }
    }
}
