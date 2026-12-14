pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// A stable hit area with a separately magnified/dragged icon. Layout never jumps.
Item {
    id: tile

    readonly property string appId: entry.appId || ""
    required property point centerInWindow
    required property var dockWindow
    property bool dragOccurred: false
    required property var entry
    property bool leftDrag: false
    readonly property real proximity: {
        if (!dockWindow.pointerInside || dockWindow.dragging)
            return 0;
        const distance = Math.abs(dockWindow.horizontal ? dockWindow.pointerX - centerInWindow.x : dockWindow.pointerY - centerInWindow.y);
        return Math.pow(Math.max(0, 1 - distance / (dockWindow.cellSize * 1.5)), 2);
    }
    property bool reorderable: false
    readonly property real zoom: visual.scale

    function animateLaunch() { dockWindow.clearTooltip(tile); bounce.play(); }
    DockBounce {
        id: bounce
        amplitude: Math.min(18, tile.dockWindow.iconSize * .38)
        enabled: !tile.dockWindow.dragging && !tile.dockWindow.fullscreenOnScreen
    }

    signal clicked(int modifiers)
    signal menuRequested(var source)
    signal middleClicked
    signal reorderRequested(string id, string beforeId)

    Accessible.name: entry.name || ""
    Accessible.role: Accessible.Button
    objectName: "dock-icon-" + (entry.id || "")
    z: mouse.drag.active ? 20 : proximity

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        border.color: Theme.alpha(Theme.accent, 0.5)
        border.width: drop.containsDrag ? 1 : 0
        color: drop.containsDrag ? Appearance.selection : "transparent"
        radius: DesktopStyle.i3 ? 0 : 12
    }
    Item {
        id: visual

        Drag.active: mouse.drag.active
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.keys: ["dock-pin"]
        Drag.source: tile
        Drag.supportedActions: Qt.MoveAction
        height: width
        opacity: mouse.pressed && !mouse.drag.active ? 0.7 : 1
        scale: mouse.drag.active ? 1.12 : 1 + tile.proximity * (DockConfig.magnification - 1)
        transformOrigin: tile.dockWindow.horizontal ? Item.Bottom : DockConfig.position === "left" ? Item.Left : Item.Right
        transform: Translate {
            x: tile.dockWindow.horizontal ? 0 : DockConfig.position === "left" ? bounce.offset : -bounce.offset
            y: tile.dockWindow.horizontal ? -bounce.offset : 0
        }
        width: tile.dockWindow.iconSize
        x: (tile.width - width) / 2
        y: tile.dockWindow.horizontal ? DockConfig.padding : (tile.height - height) / 2

        Behavior on scale {
            NumberAnimation {
                duration: DockConfig.animationDuration
                easing.type: Easing.OutCubic
            }
        }

        AppIcon {
            anchors.fill: parent
            iconSource: tile.dockWindow.desktop.appIcon(tile.entry.icon || "application-x-executable")
            visible: !["minimized", "launchpad", "downloads"].includes(tile.entry.kind)
        }
        Loader {
            anchors.fill: parent
            active: tile.entry.kind === "downloads"
            sourceComponent: Component {
                DockStackIcon {
                    dockWindow: tile.dockWindow
                    folderIcon: tile.entry.icon || "folder-downloads"
                }
            }
        }
        LaunchpadIcon {
            anchors.fill: parent
            visible: tile.entry.kind === "launchpad"
        }
        Loader {
            anchors.fill: parent
            active: tile.entry.kind === "minimized"
            sourceComponent: Component {
                DockThumbnail {
                    captureSource: tile.entry.captureSource || null
                    appIcon: tile.dockWindow.desktop.appIcon(tile.entry.icon || "application-x-executable")
                }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            color: Theme.accent
            height: 18
            radius: DesktopStyle.i3 ? 0 : 7
            visible: tile.entry.kind === "more"
            width: 22

            Text {
                anchors.centerIn: parent
                color: Theme.onAccent
                font.family: Appearance.uiFont
                font.pixelSize: 11
                text: String(tile.entry.count || "")
            }
        }
    }
    Rectangle {
        color: tile.entry.active ? Theme.accent : Theme.text
        height: 4
        radius: DesktopStyle.i3 ? 0 : 2
        visible: !!tile.entry.running && tile.entry.kind !== "minimized"
        width: tile.entry.active ? 12 : 4
        x: tile.dockWindow.horizontal ? (tile.width - width) / 2 : DockConfig.position === "left" ? 4 : tile.width - width - 4
        y: tile.dockWindow.horizontal ? tile.height - (DockConfig.padding + height) / 2 : (tile.height - height) / 2
    }
    DropArea {
        id: drop

        anchors.fill: parent
        enabled: tile.reorderable
        keys: ["dock-pin"]

        onDropped: event => {
            if (event.source && event.source.appId && event.source.appId !== tile.appId) {
                event.acceptProposedAction();
                tile.reorderRequested(event.source.appId, tile.appId);
            }
        }
    }
    MouseArea {
        id: mouse

        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        anchors.fill: parent
        anchors.leftMargin: DockConfig.position === "right" ? -tile.dockWindow.iconSize * (DockConfig.magnification - 1) : 0
        anchors.rightMargin: DockConfig.position === "left" ? -tile.dockWindow.iconSize * (DockConfig.magnification - 1) : 0

        // Include the enlarged artwork without changing the section layout.
        anchors.topMargin: tile.dockWindow.horizontal ? -tile.dockWindow.iconSize * (DockConfig.magnification - 1) : 0
        cursorShape: Qt.PointingHandCursor
        drag.axis: tile.dockWindow.horizontal ? Drag.XAxis : Drag.YAxis
        drag.target: tile.reorderable && tile.leftDrag ? visual : null
        drag.threshold: 8
        hoverEnabled: true

        onCanceled: {
            visual.Drag.cancel();
            tile.dockWindow.dragging = false;
            Qt.callLater(() => tile.leftDrag = false);
            visual.x = Qt.binding(() => (tile.width - visual.width) / 2);
            visual.y = Qt.binding(() => tile.dockWindow.horizontal ? DockConfig.padding : (tile.height - visual.height) / 2);
        }
        onClicked: event => {
            if (tile.dragOccurred)
                return;
            if (event.button === Qt.RightButton)
                tile.menuRequested(tile);
            else if (event.button === Qt.MiddleButton)
                tile.middleClicked();
            else
                tile.clicked(event.modifiers);
        }
        onEntered: tile.dockWindow.setTooltip(tile.entry.name || "", tile)
        onExited: tile.dockWindow.clearTooltip(tile)
        onPositionChanged: {
            if (drag.active) {
                tile.dragOccurred = true;
                tile.dockWindow.dragging = true;
                tile.dockWindow.clearTooltip(tile);
            }
        }
        onPressed: event => {
            tile.dragOccurred = false;
            tile.leftDrag = event.button === Qt.LeftButton;
        }
        onReleased: event => {
            if (tile.dragOccurred)
                visual.Drag.drop();
            tile.dockWindow.dragging = false;
            Qt.callLater(() => tile.leftDrag = false);
            visual.x = Qt.binding(() => (tile.width - visual.width) / 2);
            visual.y = Qt.binding(() => tile.dockWindow.horizontal ? DockConfig.padding : (tile.height - visual.height) / 2);
        }
    }
}
