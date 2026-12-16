pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"

// One serialized rule update for all monitors; keep the native bar surface stable.
Scope {
    id: state
    property bool enabled: true
    property bool pending: false
    function synchronize() {
        pending = true;
        apply();
    }
    function apply() {
        if (!enabled || !AppearanceSettings.ready || !pending || update.running)
            return;
        pending = false;
        // The Skyline bar asks the compositor for blur only as glass: its other material is a fade,
        // and a blurred edge is what the fade replaces. The other styles keep their blurred bar.
        const glass = DesktopStyle.skyline && BarBackdropState.material === "glass";
        update.command = ["hyprctl", "eval", "assert(quickshell_bar_no_blur, 'Missing quickshell bar material rule'); quickshell_bar_no_blur:set_enabled(" + (DesktopStyle.skyline && !glass ? "true" : "false") + ")"
            + "; if quickshell_bar_glass then quickshell_bar_glass:set_enabled(" + (glass ? "true" : "false") + ") end"];
        update.running = true;
    }
    Component.onCompleted: synchronize()
    onEnabledChanged: synchronize()
    Connections {
        target: DesktopStyle
        function onStyleNameChanged() {
            state.synchronize();
        }
    }
    Connections {
        target: BarBackdropState
        function onMaterialChanged() {
            state.synchronize();
        }
    }
    Connections {
        target: AppearanceSettings
        function onReadyChanged() {
            state.synchronize();
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded")
                state.synchronize();
        }
    }
    Process {
        id: update
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() && text.trim() !== "ok")
                console.warn("Bar material:", text.trim())
        }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                console.warn("Bar material:", text.trim())
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("Could not update bar blur (exit " + code + ").");
            Qt.callLater(state.apply);
        }
    }
}
