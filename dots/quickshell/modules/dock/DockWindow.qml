pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/DockAnimation.js" as DockAnimation

// A transparent edge surface. Its input region contains only the sensor and
// the revealed dock, so hidden space never intercepts application clicks.
PanelWindow {
    id: dock

    readonly property real availableAlong: (horizontal ? screen.width : screen.height - Appearance.barHeight) - 32
    readonly property real bodyHeight: horizontal ? thickness : icons.implicitHeight + DockConfig.padding * 2
    readonly property real bodyWidth: horizontal ? icons.implicitWidth + DockConfig.padding * 2 : thickness
    readonly property real bodyX: horizontal ? (width - bodyWidth) / 2 : DockConfig.position === "left" ? DockConfig.margin : width - bodyWidth - DockConfig.margin
    readonly property real bodyY: horizontal ? height - bodyHeight - DockConfig.margin : (height - bodyHeight) / 2
    readonly property real cellSize: iconSize + DockConfig.spacing
    required property var desktop
    property bool dragging: false
    property var entries: []
    property var pendingThumbnail: null
    property var pendingLaunches: []
    readonly property real extent: thickness + iconSize * (DockConfig.magnification - 1) + 38 + DockConfig.margin
    // Hyprland's fullscreen bit is 2; bit 1 is only maximized.
    // Ignore fullscreen windows parked on another workspace or monitor.
    readonly property bool fullscreenOnScreen: {
        const info = monitor?.lastIpcObject;
        if (!info)
            return false;
        const special = info.specialWorkspace?.name || "";
        const workspace = special || monitor.activeWorkspace?.name || info.activeWorkspace?.name || "";
        return Hyprland.toplevels.values.some(window => {
            const client = window.lastIpcObject;
            return client?.mapped !== false && !client?.hidden && client?.monitor === info.id && (client?.workspace?.name === workspace || client?.pinned) && (Number(client?.fullscreen) & 2) !== 0;
        });
    }
    // A special workspace overlays the normal one; both can have visible apps.
    // Dock-minimized windows never count, even if they used to be pinned.
    readonly property bool hasVisibleWindows: {
        const info = monitor?.lastIpcObject;
        if (!info)
            return false;
        const normal = monitor.activeWorkspace?.name || info.activeWorkspace?.name || "";
        const special = info.specialWorkspace?.name || "";
        return Hyprland.toplevels.values.some(window => {
            const client = window.lastIpcObject;
            const workspace = client?.workspace?.name || "";
            return client?.mapped !== false && !client?.hidden && client?.monitor === info.id && workspace !== DockConfig.minimizedWorkspace && workspace !== "" && (workspace === normal || workspace === special || client?.pinned);
        });
    }
    readonly property string trashIcon: state.folders.trashCount ? "user-trash-full" : "user-trash"
    readonly property bool horizontal: DockConfig.horizontal
    readonly property bool isFocused: Hyprland.focusedMonitor?.name === screen.name
    readonly property int iconCount: entries.filter(item => item.kind !== "separator").length
    readonly property real iconSize: Math.max(16, Math.min(DockConfig.iconSize, Math.floor((availableAlong - DockConfig.padding * 2 - DockConfig.separatorWidth * 2) / Math.max(1, iconCount)) - DockConfig.spacing))
    readonly property bool menuOpen: dockMenu.visible || settingsMenu.visible || stackMenu.visible || stackOpen
    property var recentFiles: []
    required property var stack
    readonly property bool stackOpen: folderStack.shown
    readonly property var modelEntries: {
        const minimized = DockAnimation.visibleThumbnails(state.minimizedItems, pendingThumbnail, DockConfig.maxMinimized);
        const total = state.minimizedItems.length + (pendingThumbnail && !state.minimizedItems.some(item => item.id === pendingThumbnail.id) ? 1 : 0);
        const extra = total - minimized.length;
        return [
            {
                kind: "launchpad",
                id: "launchpad",
                name: Language.tr("Aplicaciones", "Apps"),
                icon: "view-app-grid"
            }
        ].concat(state.pinnedItems, [
            {
                kind: "separator",
                id: "pinned-divider"
            }
        ], state.recentItems, [
            {
                kind: "separator",
                id: "recent-divider"
            }
        ], [
            {
                // Keeps its id when the folder changes: restore effects and
                // the minimized section are placed relative to it.
                kind: "downloads",
                id: "downloads",
                name: stack.current.name,
                icon: stack.current.icon
            }
        ], minimized, extra > 0 ? [
            {
                kind: "more",
                id: "more",
                name: Language.t("Más ventanas minimizadas"),
                icon: "view-grid",
                count: extra
            }
        ] : [], [
            {
                kind: "trash",
                id: "trash",
                name: "Papelera" + (state.folders.trashCount ? " · " + state.folders.trashCount : ""),
                // The accent theme repaints the plain names for Dolphin's sidebar;
                // the dock keeps the theme's own bin, published as "-classic".
                icon: Theme.iconMap[trashIcon + "-classic"] ? trashIcon + "-classic" : trashIcon
            }
        ]);
    }
    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === screen.name)
    readonly property bool pointerInside: dockHover.hovered
    readonly property real pointerX: dockHover.point.position.x
    readonly property real pointerY: dockHover.point.position.y
    property bool preview: false
    property bool launchPreview: false
    // Reserve the resting body plus its screen margin, not the taller envelope
    // needed by magnification/tooltips. The visual layer ignores this spacer.
    readonly property int reservedSpace: !DockConfig.autoHide && !fullscreenOnScreen ? Math.ceil(thickness + DockConfig.margin + 6) : 0
    property bool revealed: false
    // Fullscreen always wins over fixed visibility, previews and open menus.
    readonly property bool shown: !fullscreenOnScreen && (!DockConfig.autoHide || !hasVisibleWindows || revealed || preview || menuOpen || dragging || genie.performing)
    required property var state
    signal settingsRequested
    // Keep equal padding around the icon; running indicators fit inside it.
    readonly property real thickness: iconSize + DockConfig.padding * 2
    property point tooltipPoint: Qt.point(0, 0)
    property var tooltipSource: null
    property string tooltipText: ""

    function minimizeTarget(window, anchor, restoring) {
        // The new thumbnail changes the dock's width and possibly its icon size.
        // Resolve the final grid positions before measuring its destination.
        icons.forceLayout();
        const index = DockAnimation.targetIndex(entries, "window:" + state.windowAddress(window), state.windowAppId(window), anchor?.output === screen.name ? anchor.id : "", restoring);
        const slot = slots.itemAt(index);
        if (!slot)
            return null;
        const monitorInfo = monitor?.lastIpcObject;
        if (!monitorInfo)
            return null;
        // Layer-shell anchors are positioned by the compositor, so Qt's
        // mapToGlobal does not include the bottom/right layer displacement.
        const originX = !horizontal && DockConfig.position === "right" ? screen.width - width : 0;
        const originY = horizontal ? screen.height - height : 0;
        const x = monitorInfo.x + originX + bodyX + icons.x + slot.x + slot.width / 2;
        const y = monitorInfo.y + originY + bodyY + icons.y + slot.y + slot.height / 2;
        return Qt.rect(x - iconSize / 2, y - iconSize / 2, iconSize, iconSize);
    }
    ListModel {
        id: slotModel
        dynamicRoles: true
    }
    onEntriesChanged: DockAnimation.reconcileEntries(slotModel, entries)
    function closeMenusForMinimize() {
        dockMenu.visible = false;
        settingsMenu.visible = false;
        stackMenu.visible = false;
        folderStack.close();
        tooltipText = "";
    }
    DockMinimizeEffect {
        id: genie
        screen: dock.screen
        outputName: dock.screen.name
        dockWindow: dock
        state: dock.state
    }

    function activate(entry, modifiers, source) {
        if (entry.kind === "launchpad") {
            closeMenusForMinimize();
            state.hideRequested();
            state.launchpadRequested(screen.name);
        } else if (entry.kind === "app")
            state.activateApp(entry.appId, !!(modifiers & Qt.ShiftModifier), {
                output: screen.name,
                id: entry.id
            });
        else if (entry.kind === "minimized")
            state.restoreAddress(entry.address, {
                output: screen.name,
                id: entry.id
            });
        else if (entry.kind === "more")
            openAppMenu(entry, source);
        else if (entry.kind === "downloads")
            toggleStack();
        else
            state.openFolder(entry.kind);
    }
    function clearTooltip(source) {
        if (tooltipSource === source) {
            tooltipText = "";
            tooltipSource = null;
        }
    }
    function openAppMenu(entry, source) {
        settingsMenu.visible = false;
        folderStack.close();
        if (entry.kind === "downloads") {
            dockMenu.visible = false;
            clearTooltip(source);
            stackMenu.open(source);
        } else {
            stackMenu.visible = false;
            dockMenu.open(entry, source);
        }
    }
    function openStack() {
        if (fullscreenOnScreen || !visible)
            return;
        const slot = slots.itemAt(entries.findIndex(entry => entry.kind === "downloads"));
        if (!slot)
            return;
        closeMenusForMinimize();
        tooltipSource = null;
        folderStack.open(slot);
    }
    function toggleStack() {
        if (stackOpen)
            folderStack.close();
        else
            openStack();
    }
    function openSettings(source, x, y) {
        dockMenu.visible = false;
        stackMenu.visible = false;
        folderStack.close();
        tooltipText = "";
        tooltipSource = null;
        settingsMenu.open(source, x, y);
    }
    function setTooltip(text, source) {
        tooltipText = text;
        tooltipSource = source;
        tooltipPoint = source.mapToItem(contentItem, source.width / 2, source.height / 2);
    }

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-dock"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: horizontal ? Math.ceil(extent) : screen.height
    implicitWidth: horizontal ? screen.width : Math.ceil(extent + 300)
    visible: !DesktopStyle.bottom && DockConfig.enabled && (DockConfig.monitor === "all" || DockConfig.monitor === screen.name || (DockConfig.monitor === "focused" && dock.isFocused))

    mask: Region {
        item: inputArea

        Region {
            item: edgeSensor
        }
    }

    // A recent-app update must not destroy the delegate holding a drag grab.
    Component.onCompleted: entries = modelEntries
    onDraggingChanged: if (!dragging)
        Qt.callLater(() => entries = modelEntries)
    onFullscreenOnScreenChanged: {
        if (fullscreenOnScreen) {
            launchFeedback.stop();
            pendingLaunches = [];
            revealTimer.stop();
            revealed = false;
            preview = false;
            launchPreview = false;
            previewTimer.stop();
            dockMenu.visible = false;
            settingsMenu.visible = false;
            stackMenu.visible = false;
            folderStack.close();
            tooltipText = "";
            tooltipSource = null;
        }
    }
    onModelEntriesChanged: if (!dragging)
        entries = modelEntries

    anchors {
        bottom: true
        left: dock.horizontal || DockConfig.position === "left"
        right: dock.horizontal || DockConfig.position === "right"
        top: !dock.horizontal
    }
    Connections {
        function onApplicationLaunched(appId, output) {
            if (output !== dock.screen.name || dock.fullscreenOnScreen)
                return;
            if (!dock.state.pins.includes(appId) && (DockConfig.recentLimit === 0 || dock.state.isRecentExcluded(appId)))
                return;
            dock.pendingLaunches = [...new Set(dock.pendingLaunches.concat([appId]))];
            dock.preview = true;
            dock.launchPreview = true;
            dock.revealed = true;
            // 180ms to materialize the icon, then its 700ms bounce.
            previewTimer.interval = 900;
            previewTimer.restart();
            if (!launchFeedback.running)
                launchFeedback.start();
        }
        function onHideRequested() {
            dockMenu.visible = false;
            settingsMenu.visible = false;
            stackMenu.visible = false;
            folderStack.close();
            dock.preview = false;
            dock.launchPreview = false;
            previewTimer.stop();
            dock.revealed = false;
        }
        function onRevealRequested() {
            if (dock.isFocused && !dock.fullscreenOnScreen) {
                dock.preview = true;
                dock.launchPreview = false;
                dock.revealed = true;
                previewTimer.interval = 3500;
                previewTimer.restart();
            }
        }

        target: dock.state
    }
    Connections {
        function onToggleRequested() {
            if (dock.isFocused)
                dock.toggleStack();
        }

        target: dock.stack
    }
    Timer {
        id: launchFeedback
        // Let a new recent icon materialize before playing dock launch feedback.
        interval: 180
        onTriggered: {
            icons.forceLayout();
            const requests = dock.pendingLaunches;
            dock.pendingLaunches = [];
            if (dock.fullscreenOnScreen || dock.dragging)
                return;
            for (const appId of requests) {
                const index = dock.entries.findIndex(entry => entry.kind === "app" && entry.appId === appId);
                const slot = index >= 0 ? slots.itemAt(index) : null;
                if (slot)
                    slot.animateLaunch();
            }
        }
    }
    Timer {
        id: previewTimer

        interval: 3500

        onTriggered: {
            // Do not add the regular hide delay after launch feedback.
            if (dock.launchPreview && DockConfig.autoHide && !dockHover.hovered && !edgeHover.hovered && !dock.menuOpen && !dock.dragging) {
                dock.revealed = false;
                dock.tooltipText = "";
                dock.tooltipSource = null;
            }
            dock.launchPreview = false;
            dock.preview = false;
        }
    }
    Timer {
        id: revealTimer

        interval: DockConfig.showDelay

        onTriggered: if (!dock.fullscreenOnScreen)
            dock.revealed = true
    }
    Timer {
        interval: DockConfig.hideDelay
        running: DockConfig.autoHide && dock.revealed && !dockHover.hovered && !edgeHover.hovered && !dock.menuOpen && !dock.dragging && !dock.preview

        onTriggered: {
            dock.revealed = false;
            dock.tooltipText = "";
            dock.tooltipSource = null;
        }
    }
    Item {
        anchors.fill: parent

        HoverHandler {
            id: dockHover

            blocking: false
        }
        Item {
            id: edgeSensor

            height: dock.fullscreenOnScreen ? 0 : dock.horizontal ? DockConfig.edgeSize : dock.height
            width: dock.fullscreenOnScreen ? 0 : dock.horizontal ? dock.width : DockConfig.edgeSize
            x: dock.horizontal || DockConfig.position === "left" ? 0 : dock.width - DockConfig.edgeSize
            y: dock.horizontal ? dock.height - DockConfig.edgeSize : 0

            HoverHandler {
                id: edgeHover

                blocking: false

                onHoveredChanged: {
                    if (hovered && !dock.fullscreenOnScreen)
                        revealTimer.restart();
                    else
                        revealTimer.stop();
                }
            }
        }
        Item {
            id: inputArea

            height: dock.shown ? (dock.horizontal ? dock.height - y : dock.bodyHeight + 16) : 0
            width: dock.shown ? (dock.horizontal ? dock.bodyWidth + 16 : dock.thickness + dock.iconSize * (DockConfig.magnification - 1) + DockConfig.margin + 8) : 0
            x: dock.horizontal ? dock.bodyX - 8 : DockConfig.position === "left" ? 0 : dock.width - dock.thickness - dock.iconSize * (DockConfig.magnification - 1) - DockConfig.margin - 8
            y: dock.horizontal ? 24 : dock.bodyY - 8
        }
        Rectangle {
            id: surface

            border.color: Appearance.hairline
            border.width: 0
            color: Appearance.dock
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                sheen: 1
            }
            height: dock.bodyHeight
            opacity: dock.shown ? 1 : 0
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DockConfig.radius)
            visible: !dock.fullscreenOnScreen
            width: dock.bodyWidth
            x: dock.bodyX + (!dock.shown && !dock.horizontal ? (DockConfig.position === "left" ? -dock.extent : dock.extent) : 0)
            y: dock.bodyY + (!dock.shown && dock.horizontal ? dock.extent : 0)

            Behavior on opacity {
                NumberAnimation {
                    duration: DockConfig.animationDuration
                }
            }
            Behavior on x {
                NumberAnimation {
                    duration: DockConfig.animationDuration
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                NumberAnimation {
                    duration: DockConfig.animationDuration
                    easing.type: Easing.OutCubic
                }
            }

            MouseArea {
                id: dockBackground

                acceptedButtons: Qt.RightButton
                anchors.fill: parent
                enabled: !dock.dragging

                onClicked: event => dock.openSettings(dockBackground, event.x, event.y)
            }
            Grid {
                id: icons

                columns: dock.horizontal ? Math.max(1, dock.entries.length) : 1
                flow: dock.horizontal ? Grid.LeftToRight : Grid.TopToBottom
                rows: Math.max(1, dock.entries.length)
                x: dock.horizontal ? DockConfig.padding : 0
                y: dock.horizontal ? 0 : DockConfig.padding

                Repeater {
                    id: slots
                    model: slotModel

                    Item {
                        id: slot

                        function animateLaunch() {
                            dockIcon.animateLaunch();
                        }
                        required property var model
                        readonly property var modelData: DockAnimation.entrySnapshot(model)

                        height: dock.horizontal ? dock.thickness : (modelData.kind === "separator" ? DockConfig.separatorWidth : dock.cellSize)
                        objectName: "dock-slot-" + (modelData.id || "")
                        width: dock.horizontal ? (modelData.kind === "separator" ? DockConfig.separatorWidth : dock.cellSize) : dock.thickness

                        Rectangle {
                            anchors.centerIn: parent
                            color: Theme.alpha(Theme.text, 0.22)
                            height: dock.horizontal ? dock.iconSize * 0.7 : 1
                            visible: slot.modelData.kind === "separator"
                            width: dock.horizontal ? 1 : dock.iconSize * 0.7
                        }
                        DockItem {
                            id: dockIcon

                            anchors.fill: parent
                            centerInWindow: Qt.point(surface.x + icons.x + slot.x + slot.width / 2, surface.y + icons.y + slot.y + slot.height / 2)
                            dockWindow: dock
                            entry: slot.modelData
                            reorderable: slot.modelData.kind === "app" && dock.state.pins.includes(slot.modelData.appId)
                            visible: slot.modelData.kind !== "separator"

                            onClicked: modifiers => dock.activate(slot.modelData, modifiers, dockIcon)
                            onMenuRequested: source => dock.openAppMenu(slot.modelData, source)
                            onMiddleClicked: {
                                if (slot.modelData.kind === "downloads")
                                    dock.state.openFolder(DockConfig.stackFolder);
                                if (!["app", "minimized"].includes(slot.modelData.kind))
                                    return;
                                const matches = dock.state.windowsFor(slot.modelData.appId || "").filter(w => !dock.state.isMinimized(w));
                                dock.state.minimize(matches.find(w => w === Hyprland.activeToplevel) || matches[0]);
                            }
                            onReorderRequested: (id, beforeId) => Qt.callLater(() => dock.state.movePin(id, beforeId))
                        }
                    }
                }
            }
        }
        Rectangle {
            border.width: 0
            border.color: Appearance.hairline
            color: Appearance.panel
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                strength: .8
            }
            height: 29
            radius: DesktopStyle.i3 ? 0 : 9
            visible: dock.shown && !!dock.tooltipText && !dock.menuOpen && !dock.dragging
            width: Math.min(320, tooltip.implicitWidth + 22)
            x: dock.horizontal ? Math.max(6, Math.min(dock.tooltipPoint.x - width / 2, dock.width - width - 6)) : DockConfig.position === "left" ? dock.bodyX + dock.bodyWidth + 8 : dock.bodyX - width - 8
            y: dock.horizontal ? dock.bodyY - dock.iconSize * (DockConfig.magnification - 1) - height - 7 : Math.max(6, Math.min(dock.tooltipPoint.y - height / 2, dock.height - height - 6))

            Text {
                id: tooltip

                anchors.centerIn: parent
                color: Theme.text
                elide: Text.ElideRight
                font.family: Appearance.uiFont
                font.pixelSize: 12
                text: dock.tooltipText
                textFormat: Text.PlainText
                width: Math.min(298, implicitWidth)
            }
        }
    }
    DockReservation {
        dockWindow: dock
    }
    DockSettingsMenu {
        id: settingsMenu

        dockWindow: dock
        onSettingsRequested: dock.settingsRequested()
    }
    DockStack {
        id: folderStack

        dockWindow: dock
    }
    DockStackMenu {
        id: stackMenu

        dockWindow: dock
    }
    DockMenu {
        id: dockMenu

        dockWindow: dock
        state: dock.state
    }
}
