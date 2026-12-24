pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick

// Brings the screens back when you return, in case hypridle does not: see
// utils/wakeScreens. Hypridle still does all the dimming and turning off.
Scope {
    id: recovery

    property bool enabled: true

    IdleMonitor {
        // Shorter than any of hypridle's times, and counting only the keyboard
        // and the pointer: whatever hypridle did, this was idle before it.
        enabled: recovery.enabled
        respectInhibitors: false
        timeout: 30

        onIsIdleChanged: {
            if (!isIdle)
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/dots/.scripts/utils/wakeScreens"]);
        }
    }
}
