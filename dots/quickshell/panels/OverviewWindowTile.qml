pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Rectangle {
    id: tile
    required property var controller
    required property var windowData
    property bool listMode: false
    property bool swapTarget: false
    readonly property string applicationName: controller.appName(windowData)
    readonly property string windowTitle: (windowData?.title || "").trim()
    readonly property bool showWindowTitle: windowTitle.length > 0 && windowTitle !== applicationName
    readonly property bool showName: listMode || (height >= 33 && width >= 32)
    readonly property bool chosen: controller.selectedWindow === windowData
    readonly property bool beingDragged: controller.dragActive && controller.dragPayload?.address === controller.windowAddress(windowData)
    color: swapTarget || chosen ? Appearance.uiSelection : mouse.containsMouse ? Appearance.uiHover : "transparent"
    border.width: swapTarget ? 1 : 0
    border.color: Appearance.uiAccent
    radius: DesktopStyle.i3 ? 0 : listMode ? 12 : 10
    SurfaceEdge {
        anchors.fill: parent
        radius: tile.radius
        strength: .55
        visible: tile.color.a > 0
    }
    Behavior on color {
        ColorAnimation {
            duration: 100
        }
    }
    opacity: beingDragged ? 0.4 : 1

    AppIcon {
        id: icon
        x: tile.listMode ? 12 : (parent.width - width) / 2
        y: (parent.height - height - (tile.showName && !tile.listMode ? 16 : 0)) / 2
        width: tile.listMode ? 30 : Math.max(0, Math.min(34, parent.width - 6, parent.height - (tile.showName ? 22 : 4)))
        height: width
        iconSource: tile.controller.icon(tile.windowData)
    }
    Text {
        x: tile.listMode ? 54 : 4
        y: tile.listMode ? 11 : icon.y + icon.height + 2
        width: tile.listMode ? Math.max(1, parent.width - 240) : Math.max(0, parent.width - 8)
        visible: tile.showName
        text: tile.listMode ? tile.windowTitle || tile.applicationName : tile.applicationName
        textFormat: Text.PlainText
        color: Appearance.uiText
        elide: Text.ElideRight
        horizontalAlignment: tile.listMode ? Text.AlignLeft : Text.AlignHCenter
        font.family: Appearance.uiFont
        font.pixelSize: tile.listMode ? 13 : 11
        font.bold: tile.chosen
    }
    Text {
        x: 54
        y: 33
        width: Math.max(1, parent.width - 240)
        visible: tile.listMode
        text: tile.applicationName
        textFormat: Text.PlainText
        color: Appearance.uiMuted
        elide: Text.ElideRight
        horizontalAlignment: tile.listMode ? Text.AlignLeft : Text.AlignHCenter
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        visible: tile.listMode
        width: 164
        text: tile.controller.workspaceLabel(tile.controller.workspaceName(tile.windowData))
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        color: Appearance.uiMuted
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    ToolTip {
        id: titleTip
        parent: tile
        delay: 450
        visible: mouse.containsMouse && !tile.controller.dragActive && !tile.controller.menuOpen
        text: tile.showWindowTitle ? tile.applicationName + "\n" + tile.windowTitle : tile.applicationName
        width: Math.min(380, implicitWidth)
        background: Rectangle {
            color: Theme.alpha(Appearance.panel, .98)
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                strength: .8
            }
            border.color: Appearance.hairline
            border.width: 0
            radius: DesktopStyle.i3 ? 0 : 9
        }
        contentItem: Text {
            text: titleTip.text
            textFormat: Text.PlainText
            color: Appearance.uiText
            font.family: Appearance.uiFont
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
    }
    MouseArea {
        id: mouse
        property point pressPosition
        property bool suppressClick: false
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        preventStealing: !tile.listMode
        pressAndHoldInterval: 275
        cursorShape: tile.beingDragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        // The window comes along as soon as the pointer moves with the button down, or after holding it still.
        function lift(event) {
            suppressClick = true;
            if (tile.controller.busy)
                return;
            tile.controller.prepareDrag(tile.windowData, mapToItem(tile.controller.contentItem, event.x, event.y));
            tile.controller.dragActive = !!tile.controller.dragPayload;
        }
        onPressed: event => {
            if (event.button === Qt.LeftButton) {
                pressPosition = Qt.point(event.x, event.y);
                suppressClick = false;
            }
            tile.controller.selectWindow(tile.windowData);
        }
        onPressAndHold: event => {
            if (tile.listMode || event.button !== Qt.LeftButton || suppressClick || tile.controller.busy) {
                event.accepted = false;
                return;
            }
            lift(event);
        }
        onPositionChanged: event => {
            if (tile.beingDragged) {
                tile.controller.positionDrag(mapToItem(tile.controller.contentItem, event.x, event.y));
            } else if (!tile.listMode && !suppressClick && (pressedButtons & Qt.LeftButton)
                && Math.hypot(event.x - pressPosition.x, event.y - pressPosition.y) >= 8) {
                lift(event);
            }
        }
        onReleased: event => {
            if (event.button !== Qt.LeftButton || !tile.beingDragged)
                return;
            tile.controller.positionDrag(mapToItem(tile.controller.contentItem, event.x, event.y));
            tile.controller.finishDrag();
        }
        onCanceled: tile.controller.cancelDrag()
        onClicked: event => {
            if (event.button === Qt.RightButton)
                tile.controller.openMenu(tile.windowData, mapToItem(tile.controller.contentItem, event.x, event.y));
            else if (!suppressClick)
                tile.controller.activate(tile.windowData);
        }
    }
}
