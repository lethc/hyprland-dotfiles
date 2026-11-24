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
    readonly property string applicationName: controller.appName(windowData)
    readonly property string windowTitle: (windowData?.title || "").trim()
    readonly property bool showWindowTitle: windowTitle.length > 0 && windowTitle !== applicationName
    readonly property bool chosen: controller.selectedWindow === windowData
    readonly property bool beingDragged: controller.dragActive && controller.dragPayload?.address === controller.windowAddress(windowData)
    color: chosen ? Appearance.uiSelection : mouse.containsMouse ? Appearance.uiHover : "transparent"
    border.width: 0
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
        y: tile.listMode ? (parent.height - height) / 2 : Math.max(4, (parent.height - height - 18) / 2)
        width: tile.listMode ? 30 : Math.max(16, Math.min(34, parent.height - 26))
        height: width
        iconSource: tile.controller.icon(tile.windowData)
    }
    Text {
        x: tile.listMode ? 54 : 4
        y: tile.listMode ? 11 : parent.height - 20
        width: tile.listMode ? Math.max(1, parent.width - 240) : parent.width - 8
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
        visible: mouse.containsMouse && !tile.controller.dragActive
        text: tile.showWindowTitle ? tile.applicationName + "\n" + tile.windowTitle : tile.applicationName
        width: Math.min(380, implicitWidth)
        background: Rectangle {
            color: Appearance.panel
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
        property bool moved: false
        property bool leftPress: false
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        drag.target: leftPress && !tile.listMode ? tile.controller.dragItem : null
        drag.threshold: 8
        onPressed: event => {
            moved = false;
            leftPress = event.button === Qt.LeftButton;
            tile.controller.selectWindow(tile.windowData);
            if (leftPress && !tile.listMode)
                tile.controller.prepareDrag(tile.windowData, mapToItem(tile.controller.contentItem, event.x, event.y));
        }
        onPositionChanged: event => {
            if (drag.active) {
                moved = true;
                tile.controller.dragActive = true;
            }
        }
        onReleased: event => {
            if (moved)
                tile.controller.finishDrag();
            else
                tile.controller.cancelDrag();
            Qt.callLater(() => mouse.leftPress = false);
        }
        onCanceled: tile.controller.cancelDrag()
        onClicked: event => {
            if (!moved && tile.listMode && event.button === Qt.LeftButton)
                tile.controller.activate(tile.windowData);
        }
        onDoubleClicked: event => {
            if (!moved)
                tile.controller.activate(tile.windowData);
        }
    }
}
