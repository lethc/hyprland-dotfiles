pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import QtQuick
import "../../core"
import "../../core/BarInk.js" as Ink
import "../notifications"
import "../tasks"
import "../../services"
import "../../widgets"

// One bar per screen. This file only owns monitor state and the section layout.
PanelWindow {
    id: bar

    readonly property real barOffsetY: DesktopStyle.barY(screen.height,height)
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
    // A see-through bar has no material to keep its text readable. Over a light wallpaper (or a
    // dark one with a light theme) the neutral text and glyphs turn over, easing in and out; over
    // one that is light and dark by turns the bar gets a scrim instead. See core/BarInk.js.
    readonly property var inkPlan: Ink.planFor(BarBackdropState.stripFor(screen.name), Theme.background, BarBackdropState.material, Theme.text)
    property real inkFlip: inkPlan.flip ? 1 : 0
    Behavior on inkFlip {
        NumberAnimation {
            duration: 240
        }
    }
    // What the fade or glass is made of: the theme's background, or, in a light theme over a wallpaper
    // that is not light, its ink, so the bar is a dark fade under light text (core/BarInk.js).
    property color barTint: inkPlan.dark ? Theme.text : Theme.background
    Behavior on barTint {
        ColorAnimation {
            duration: 240
        }
    }
    required property var network
    required property var updates
    required property var sunset
    // BrightnessState: the light of each screen.
    property var light: null
    required property var ticktick
    // Prefer the live workspace property: lastIpcObject arrives through a
    // separate monitor snapshot refresh. A visible special workspace still wins.
    readonly property string taskWorkspaceName: {
        const special = monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        return (special !== DockConfig.minimizedWorkspace ? special : "") || monitor?.activeWorkspace?.name || monitor?.lastIpcObject?.activeWorkspace?.name || "";
    }
    required property var vpn
    required property var bluetooth
    required property var capture
    required property var recorder
    function registerControlBar() {
        const origin = monitor?.lastIpcObject || {
            x: 0,
            y: 0
        };
        ControlCenter.setRegion(screen.name, "bar", {
            x: origin.x,
            y: origin.y + DesktopStyle.barY(screen.height,height) - (DesktopStyle.bottom ? 12 : 0),
            width: width,
            height: height,
            dropHeight: height + 12
        });
    }
    Component.onCompleted: Qt.callLater(registerControlBar)
    onWidthChanged: Qt.callLater(registerControlBar)
    onHeightChanged: Qt.callLater(registerControlBar)
    Connections {
        target: DesktopStyle
        function onBottomChanged() { Qt.callLater(bar.registerControlBar); }
    }
    onMonitorChanged: Qt.callLater(registerControlBar)
    Component.onDestruction: if (screen) {
        ControlCenter.removeOutput(screen.name);
        BarLayout.requestPreviews(screen.name, false);
        BarLayout.removePreview(screen.name);
    }
    Connections {
        target: bar.monitor
        function onLastIpcObjectChanged() {
            bar.registerControlBar();
        }
    }
    IdleInhibitor {
        window: bar
        enabled: PresentationMode.active
    }
    WlrLayershell.namespace: "quickshell-bar"
    color: "transparent"
    implicitHeight: Appearance.barHeight

    anchors {
        left: true
        right: true
        top: !DesktopStyle.bottom
        bottom: DesktopStyle.bottom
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
        bluetooth: bar.bluetooth
        capture: bar.capture
        recorder: bar.recorder
    }
    NotificationToasts {
        barWindow: bar
        historyVisible: popups.historyVisible
        hub: bar.hub
    }
    // Tells the editing of the bar that it is still in use.
    HoverHandler {
        onHoveredChanged: ControlCenter.touchBar("bar:" + bar.screen.name, hovered)
    }
    BarSurface {
        id: surface
        anchors.fill: parent
        editing: BarLayout.unlocked
        material: BarBackdropState.material
        scrim: bar.inkPlan.scrim
        tint: bar.barTint
    }
    // The rest of the fade under the bar, and what shows beside the rounded corners of a window that fills the screen.
    BarFade {
        barWindow: bar
        material: DesktopStyle.skyline ? BarBackdropState.material : ""
        scrim: bar.inkPlan.scrim
        tint: bar.barTint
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
    // i3 style: its own bar plus a strip of workspace tabs at the top.
    function activateWorkspace(name) {
        // Lua mode needs numeric selectors for numbered workspaces and name: for named ones.
        const selector = /^[1-9][0-9]*$/.test(name) ? String(Number(name)) : JSON.stringify("name:" + name);
        const special = monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        let command = "";
        if (special.startsWith("special:"))
            command += "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(special.substring(8)) + ")); ";
        command += "hl.dispatch(hl.dsp.focus({ workspace = " + selector + " }))";
        Language.execDetached(["hyprctl", "eval", command]);
    }
    I3Bar {
        anchors.fill: parent
        visible: DesktopStyle.i3
        barWindow: bar
        desktop: bar.desktop
        capture: bar.capture
        recorder: bar.recorder
        onWorkspaceRequested: name => bar.activateWorkspace(name)
        onTrayMenuRequested: (item, positionX) => popups.openTray(item, positionX)
        onStatusRequested: (module, item) => {
            if (module === "tztime")
                popups.toggleCalendar(item);
            else if (module === "wireless" || module === "ethernet" || module === "internet")
                popups.openWifi();
            else if (module === "battery")
                popups.showDetails(true, item);
            else if (module === "volume")
                popups.activateControl("volume", true);
            else if (module === "recording")
                popups.toggleRecording(item);
            else if (module === "screen-recorder")
                bar.recorder.stop();
            else if (module !== "ipv6")
                popups.showDetails(false, item);
        }
    }
    LazyLoader {
        active: DesktopStyle.i3
        I3Tabs {
            barWindow: bar
            onWorkspaceRequested: name => bar.activateWorkspace(name)
        }
    }
    DeepinBar {
        anchors.fill:parent;visible:DesktopStyle.deepin
        barWindow:bar;desktop:bar.desktop;rightWidth:status.width+32+(reminder.visible?reminder.width+4:0)
        onLauncherRequested:popups.toggleDeepinLauncher()
        onSearchRequested:popups.toggleLauncher()
        onWindowsRequested:bar.commands.toggleWindows()
        onTaskMenuRequested:(target,x)=>popups.toggleTaskMenu(target,x)
    }
    // The sections that carry the bar's text: see BarInkLayer.
    BarInkLayer {
        anchors.fill: parent
        flip: bar.inkFlip

        BarIslands {
            surface: leftModules
            islands: leftModules.islands
        }
        BarIslands {
            surface: status
            islands: status.islands
        }
        LeftModules {
            id: leftModules
            visible:!DesktopStyle.deepin && !DesktopStyle.i3
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            availableWidth: Math.max(0, (reminder.visible ? reminder.x : status.x) - 24)
            barWindow: bar
            desktop: bar.desktop
            menus: bar.globalMenus
            desktopMenus: desktopMenu
            workspaceLayouts: workspaceLayoutState
            onLauncherRequested: popups.toggleLauncher()
            onLogoMenuRequested: item => popups.toggleLogoMenu(item)
            onWorkspaceNameMenuRequested: item => popups.toggleWorkspaceNameMenu(item)
            onWindowsRequested: bar.commands.toggleWindows()
            onWorkspaceLayoutMenuRequested: item => popups.openWorkspaceLayoutMenu(item)
            onWorkspaceLayoutHoverChanged: inside => popups.setLayoutTriggerHovered(inside)
            onWorkspaceLayoutMenuToggled: item => popups.toggleWorkspaceLayoutMenu(item)
            onActivationRequested: popups.dismissTaskMenu()
            onContextMenuRequested: (target, positionX) => popups.toggleTaskMenu(target, positionX)
            onDesktopActionRequested: (action, item) => popups.openDesktopAction(action, item)
        }
        DesktopMenuModel {
            id: desktopMenu

            enabled: bar.isFocused && !bar.globalMenus.active
            workspaceName: bar.taskWorkspaceName
        }
        BarTile {
            id: deepinTrayToggle
            // Only the tray icons fold behind it; without any there is nothing to show.
            visible:DesktopStyle.deepin && SystemTray.items.values.length > 0
            anchors.right:status.left;anchors.rightMargin:4;anchors.verticalCenter:parent.verticalCenter
            implicitWidth:26;icon:status.deepinExpanded?"chevron_right":"chevron_left";interactive:true
            tooltipText:status.deepinExpanded?Language.tr("Contraer bandeja", "Collapse tray"):Language.tr("Expandir bandeja", "Expand tray")
            onClicked:status.deepinExpanded=!status.deepinExpanded
        }
        // A timed reminder opens the calendar's list for today.
        ReminderChip {
            id: reminder
            enabled: !DesktopStyle.i3
            opacity: DesktopStyle.i3 ? 0 : 1
            anchors.right: DesktopStyle.deepin ? deepinTrayToggle.left : status.left
            anchors.rightMargin: visible ? Appearance.barControlSpacing : 0
            anchors.verticalCenter: parent.verticalCenter
            store: bar.ticktick
            onOpenRequested: popups.showTasks()
        }
        Connections {
            target: bar.ticktick
            // "Ver tareas" on a reminder's notification.
            function onPanelRequested(output) {
                if (output ? output === bar.screen.name : bar.isFocused)
                    popups.showTasks();
            }
            function onCreateRequested() {
                if (bar.isFocused)
                    popups.toggleNewTask();
            }
        }
        StatusModules {
            id: status
            visible: !DesktopStyle.i3
            controlProvider: popups.controlPanel

            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            barWindow: bar
            desktop: bar.desktop
            hub: bar.hub
            network: bar.network
            sunset: bar.sunset
            light: bar.light
            updates: bar.updates
            vpn: bar.vpn
            bluetooth: bar.bluetooth
            capture: bar.capture
            recorder: bar.recorder

            onControlRequested: (id, details) => popups.activateControl(id, details)
            onControlOptionsRequested: id => popups.customizeControl(id)
            onClockMenuRequested: item => popups.toggleClockMenu(item)
            onCalendarRequested: popups.toggleDate("calendar")
            onNotificationsRequested: popups.toggleDate("notifications")
            onClockPointed: tab => popups.clockPointed(tab)
            onStatsMenuRequested: item => popups.toggleStatsMenu(item)
            onDetailsRequested: (battery, item) => popups.showDetails(battery, item)
            onPowerRequested: popups.togglePower()
            onSettingsRequested: popups.toggleSettingsPanel()
            onUpdatesRequested: item => popups.toggleUpdates(item)
            onUpdatesMenuRequested: item => popups.toggleUpdatesMenu(item)
            onThemeRequested: item => popups.toggleTheme(item)
            onColoursRequested: popups.openColours()
            onTrayRequested: (item, positionX) => popups.openTray(item, positionX)
            onVpnRequested: popups.openVpn()
            onBluetoothRequested: item => popups.toggleBluetooth(item)
            onRecordingRequested: item => popups.toggleRecording(item)
            onScreenRecorderRequested: item => popups.toggleScreenRecorder(item)
            onWifiRequested: popups.openWifi()
        }
    }
}
