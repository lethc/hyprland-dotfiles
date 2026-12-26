pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "WidgetSpace.js" as Logic

// Where the desktop widgets are, for the "beside" layout: Hyprland opens and snaps the windows of its
// workspaces in the rest of the monitor (config/widget_space.lua). Also the layouts chosen for each
// workspace, which only Hyprland knows after this shell restarts.
Scope {
    id: root

    property var rects: ({})
    property var modes: ({})
    // monitor -> [left, right] in pixels, only the ones that show a widget; [0, 0] in the middle.
    readonly property var spaces: {
        const result = {};
        for (const output in rects)
            result[output] = Logic.columns(rects[output].rects, rects[output].width);
        return result;
    }
    readonly property string code: Logic.lua(spaces)
    onCodeChanged: delay.restart()

    // Where the widgets of a monitor are; none when it shows none.
    function report(output, places, width) {
        if (!output)
            return;
        const next = Object.assign({}, rects);
        if (places.length)
            next[output] = {rects: places, width: width};
        else
            delete next[output];
        rects = next;
    }
    function modeOf(name) {
        return modes[name] || HyprSettings.effectiveLayout;
    }
    // Whether a monitor shows a widget. The "beside" layout is only offered there; without one it is
    // the plain floating layout, and it is called that.
    function on(output) {
        return output in spaces;
    }
    function shownMode(output, workspace) {
        const mode = modeOf(workspace);
        return mode === "beside" && !on(output) ? "auto" : mode;
    }
    // What the windows of a workspace leave free at each side.
    function insets(output, workspace) {
        return modeOf(workspace) === "beside" ? spaces[output] || [0, 0] : [0, 0];
    }

    Timer {
        id: delay
        // The widget takes a moment to appear when the shell starts: do not hurry to say there is none.
        interval: Object.keys(root.spaces).length ? 200 : 2500
        running: true
        onTriggered: worker.running ? restart() : worker.running = true
    }
    Process {
        id: worker
        command: ["hyprctl", "repl", 'return require("config.widget_space").update(' + root.code + ')']
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.startsWith("error"))
                    console.warn("Widget space: " + text.trim());
                else
                    root.modes = Logic.modes(text.trim());
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                delay.restart();
            else if (event.name === "custom" && event.data.startsWith("workspace-layout,"))
                root.modes = Object.assign({}, root.modes, Logic.modes(event.data.slice(17)));
        }
    }
}
