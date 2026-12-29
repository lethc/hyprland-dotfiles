pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"
import "StageLogic.js" as Logic
import "../panels/WorkspaceOverview.js" as Overview

// The strip of workspaces of each monitor (modules/stage): whether it is on, how each monitor shows it
// and what is done with it. Nothing is running while it is off.
Scope {
    id: stage

    required property var snap
    required property var desktop
    readonly property bool enabled: AppearanceSettings.ready && AppearanceSettings.stageEnabled
    // Opposite to a dock at the left, which has that edge.
    readonly property bool rightSide: DockConfig.enabled && !DesktopStyle.bottom && DockConfig.position === "left"
    property var homeOf: ({})
    // The strips take their pictures again when it changes.
    property int revision: 0

    function modeOf(screen) {
        return Logic.mode(AppearanceSettings.stageModes, screen.name, screen.width);
    }
    readonly property var spaces: {
        const result = {};
        if (enabled)
            for (const screen of Quickshell.screens)
                if (modeOf(screen) === "fixed")
                    result[screen.name] = rightSide ? [0, Logic.WIDTH] : [Logic.WIDTH, 0];
        return result;
    }
    readonly property string code: Logic.spaceCode(spaces)
    onCodeChanged: delay.restart()

    // Each window with its workspace, the last used first.
    readonly property var entries: !enabled ? [] : Overview.frontFirst(Hyprland.toplevels.values.filter(w => w?.workspace?.name && w.lastIpcObject?.mapped !== false))
        .map(w => ({window: w, workspace: w.workspace.name, monitor: w.workspace.monitor?.name || "", pinned: w.lastIpcObject?.pinned === true}))

    function icon(window) {
        const id = window?.wayland?.appId || window?.lastIpcObject?.class || "";
        const name = DesktopEntries.heuristicLookup(id)?.icon || id || "application-x-executable";
        return name.startsWith("/") ? "file://" + name : desktop.appIcon(name);
    }
    function label(name) {
        return /^[0-9]+$/.test(name) ? name : Overview.label(name, Language.t);
    }
    function go(output, name) {
        if (!Logic.valid(name))
            return;
        const special = Hyprland.monitors.values.find(m => m.name === output)?.lastIpcObject?.specialWorkspace?.name || "";
        Language.execDetached(["hyprctl", "eval", Logic.goCode(output, special, name)]);
    }
    function send(window, name) {
        if (!sender.running) {
            sender.command = ["hyprctl", "repl", Logic.sendCode(window, name)];
            sender.running = true;
        }
    }

    Process {
        id: sender
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("Workspace strip: " + text.trim())
        }
        onExited: refresh.restart()
    }
    Timer {
        id: delay
        interval: 60
        running: true
        onTriggered: spacer.running ? restart() : spacer.running = true
    }
    Process {
        id: spacer
        command: ["hyprctl", "repl", stage.code]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "ok")
                console.warn("Workspace strip: " + text.trim())
        }
    }
    Process {
        id: rules
        command: ["hyprctl", "workspacerules", "-j"]
        running: stage.enabled
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    stage.homeOf = Overview.homes(JSON.parse(text));
                } catch (e) {
                    stage.homeOf = {};
                }
            }
        }
    }
    // After the last event of a burst: a window that is closing must not be captured.
    Timer {
        id: refresh
        interval: 350
        onTriggered: {
            Hyprland.refreshToplevels();
            ++stage.revision;
        }
    }
    onEnabledChanged: if (enabled)
        refresh.restart()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                delay.restart();
                if (stage.enabled)
                    rules.running = true;
            } else if (stage.enabled && ["workspacev2", "focusedmonv2", "activewindowv2", "openwindow", "closewindow", "movewindowv2", "moveworkspacev2", "changefloatingmode"].includes(event.name)) {
                refresh.restart();
            }
        }
    }
    IpcHandler {
        target: "stage"
        function toggle(): void { AppearanceSettings.setStageEnabled(!AppearanceSettings.stageEnabled); }
        function mode(output: string, value: string): void { AppearanceSettings.setStageMode(output, value); }
        function status(): string {
            return JSON.stringify({
                enabled: stage.enabled,
                modes: Quickshell.screens.map(s => [s.name, stage.modeOf(s)]),
                spaces: stage.spaces,
                revision: stage.revision,
                workspaces: Quickshell.screens.map(s => [s.name, Logic.stages(stage.entries, s.name, Hyprland.monitors.values.find(m => m.name === s.name)?.activeWorkspace?.name || "")])
            });
        }
    }
}
