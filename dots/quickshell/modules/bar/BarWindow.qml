pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../notifications"
import "../../services"

// One bar per screen. This file only owns monitor state and the section layout.
PanelWindow {
    id: bar

    required property var commands
    required property var desktop
    required property var dockState
    required property var globalMenus
    required property var hub
    // In 0.3.2 Monitor.focused may stay false after deferred initialization.
    // The focused-monitor identity updates correctly, including across screens.
    readonly property bool isFocused: !Hyprland.focusedMonitor || Hyprland.focusedMonitor.name === screen.name
    required property var scriptMenus
    required property var launcherState
    readonly property var monitor: Hyprland.monitorFor(screen)
    required property var network
    required property var updates
    required property var sunset
    // Named workspaces have no numeric ID; a visible special workspace wins.
    readonly property string taskWorkspaceName: {
        const special = monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        return (special !== DockConfig.minimizedWorkspace ? special : "") || monitor?.lastIpcObject?.activeWorkspace?.name || monitor?.activeWorkspace?.name || "";
    }
    required property var vpn

    function registerControlBar() {
        const origin = monitor?.lastIpcObject || {
            x: 0,
            y: 0
        };
        ControlCenter.setRegion(screen.name, "bar", {
            x: origin.x,
            y: origin.y,
            width: width,
            height: height,
            dropHeight: height + 12
        });
    }
    Component.onCompleted: Qt.callLater(registerControlBar)
    onWidthChanged: Qt.callLater(registerControlBar)
    onHeightChanged: Qt.callLater(registerControlBar)
    onMonitorChanged: Qt.callLater(registerControlBar)
    Component.onDestruction: if (screen)
        ControlCenter.removeOutput(screen.name)
    Connections {
        target: bar.monitor
        function onLastIpcObjectChanged() {
            bar.registerControlBar();
        }
    }
    WlrLayershell.namespace: "quickshell-bar"
    color: "transparent"
    implicitHeight: 24

    anchors {
        left: true
        right: true
        top: true
    }
    WorkspaceLayoutState {
        id: workspaceLayoutState
        barWindow: bar
    }
    BarPopups {
        id: popups

        barWindow: bar
        workspaceLayouts: workspaceLayoutState
        commands: bar.commands
        desktop: bar.desktop
        dockState: bar.dockState
        hub: bar.hub
        scriptMenus: bar.scriptMenus
        launcherState: bar.launcherState
        updates: bar.updates
        vpn: bar.vpn
    }
    NotificationToasts {
        barWindow: bar
        historyVisible: popups.historyVisible
        hub: bar.hub
    }
    Rectangle {
        anchors.fill: parent
        color: Appearance.bar

        Rectangle {
            anchors.fill: parent
            color: Theme.accent
            opacity: BarLayout.unlocked ? 0.07 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 150
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            color: BarLayout.unlocked ? Theme.alpha(Theme.accent, 0.8) : Appearance.divider
            height: 1
            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }
        }
    }
    // Behind controls: their right-click actions retain precedence.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onPressed: event => {
            const leftPoint = mapToItem(leftModules, event.x, event.y);
            const rightPoint = mapToItem(status, event.x, event.y);
            if (leftModules.hasControlAt(leftPoint.x, leftPoint.y) || status.hasControlAt(rightPoint.x, rightPoint.y))
                event.accepted = false;
        }
        onClicked: event => popups.openBarMenu(event.x)
    }
    LeftModules {
        id: leftModules
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        availableWidth: Math.max(0, status.x - 24)
        barWindow: bar
        desktop: bar.desktop
        menus: bar.globalMenus
        desktopMenus: desktopMenu
        workspaceLayouts: workspaceLayoutState
        onLauncherRequested: popups.toggleLauncher()
        onLogoMenuRequested: item => popups.toggleLogoMenu(item)
        onWorkspaceNameMenuRequested: item => popups.toggleWorkspaceNameMenu(item)
        onWorkspaceLayoutMenuRequested: item => popups.openWorkspaceLayoutMenu(item)
        onWorkspaceLayoutHoverChanged: inside => popups.setLayoutTriggerHovered(inside)
        onActivationRequested: popups.dismissTaskMenu()
        onContextMenuRequested: (target, positionX) => popups.toggleTaskMenu(target, positionX)
        onDesktopActionRequested: (action, item) => popups.openDesktopAction(action, item)
    }
    DesktopMenuModel {
        id: desktopMenu

        enabled: bar.isFocused && !bar.globalMenus.active
        workspaceName: bar.taskWorkspaceName
    }
    StatusModules {
        id: status
        controlProvider: popups.controlPanel

        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        barWindow: bar
        desktop: bar.desktop
        hub: bar.hub
        network: bar.network
        sunset: bar.sunset
        updates: bar.updates
        vpn: bar.vpn

        onControlRequested: (id, details) => popups.activateControl(id, details)
        onControlOptionsRequested: id => popups.customizeControl(id)
        onClockMenuRequested: item => popups.toggleClockMenu(item)
        onCalendarRequested: item => popups.toggleCalendar(item)
        onStatsMenuRequested: item => popups.toggleStatsMenu(item)
        onDetailsRequested: (battery, item) => popups.showDetails(battery, item)
        onPowerRequested: popups.togglePower()
        onSettingsRequested: popups.toggleSettingsPanel()
        onUpdatesRequested: item => popups.toggleUpdates(item)
        onUpdatesMenuRequested: item => popups.toggleUpdatesMenu(item)
        onThemeRequested: item => popups.toggleTheme(item)
        onTrayRequested: (item, positionX) => popups.openTray(item, positionX)
        onVpnRequested: popups.openVpn()
        onWifiRequested: popups.openWifi()
    }
}
