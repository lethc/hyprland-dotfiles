pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Let the initial IPC batches settle before views subscribe to their objects.
// Qt 6.12 can crash in endPropertyUpdateGroup when startup creates/deletes view
// bindings while Hyprland is still filling its first toplevel snapshot.
Scope {
    id: startup

    property bool ready: false

    function settle() {
        if (!ready)
            quietPeriod.restart();
    }

    Timer {
        id: quietPeriod

        interval: 200
        running: true

        onTriggered: {
            if (!Hyprland.monitors.values.length || !Hyprland.workspaces.values.length) {
                restart();
                return;
            }
            startup.ready = true;
        }
    }
    Connections {
        target: Hyprland.monitors

        function onValuesChanged() {
            startup.settle();
        }
    }
    Connections {
        target: Hyprland.workspaces

        function onValuesChanged() {
            startup.settle();
        }
    }
    Connections {
        target: Hyprland.toplevels

        function onValuesChanged() {
            startup.settle();
        }
    }
}
