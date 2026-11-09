pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import QtQuick

// Paths are relative to the shell entrypoint, never to the component's folder.
QtObject {
    readonly property string appIcons: Quickshell.shellPath("assets/AppIcons.json")
    readonly property string appearanceState: Quickshell.shellPath("state/appearance.json")
    readonly property string archLogo: Quickshell.shellPath("assets/ArchLinux.svg")
    readonly property string barLayoutState: Quickshell.shellPath("state/bar-layout.json")
    readonly property string controlCenterState: Quickshell.shellPath("state/control-center.json")
    readonly property string dockDefaults: Quickshell.shellPath("config/dock.json")
    readonly property string dockConfig: Quickshell.shellPath("state/dock-config.json")
    readonly property string dockState: Quickshell.shellPath("state/dock-state.json")
    readonly property string launcherState: Quickshell.shellPath("state/launcher-state.json")
    readonly property string notificationHistory: Quickshell.shellPath("state/notification-history.json")
    readonly property string trayBluetooth: Quickshell.shellPath("assets/TrayBluetooth.svg")
    readonly property string trayChatGPT: Quickshell.shellPath("assets/TrayChatGPT.svg")

    function script(name) {
        return Quickshell.shellPath("scripts/" + name);
    }
}
