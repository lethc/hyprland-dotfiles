pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Keeps the position and size of the windows up to date for the plans of the bar. Hyprland
// tells when a window opens, moves to another workspace or floats, but not when it is dragged
// or resized: for that, a slow reading.
Scope {
    id: geometry

    property bool enabled: false

    Timer {
        id: soon
        interval: 120
        onTriggered: Hyprland.refreshToplevels()
    }
    Timer {
        interval: 3000
        repeat: true
        running: geometry.enabled
        triggeredOnStart: true
        onTriggered: Hyprland.refreshToplevels()
    }
    Connections {
        target: Hyprland
        enabled: geometry.enabled
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "fullscreen", "activewindowv2", "workspacev2", "togglegroup", "moveintogroup", "moveoutofgroup", "configreloaded"].includes(event.name))
                soon.restart();
        }
    }
}
