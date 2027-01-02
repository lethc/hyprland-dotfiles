pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// A capture that stays over the windows. Its surface is the whole monitor, so moving it does not
// move what the pointer is measured from; only the picture takes the pointer.
PanelWindow {
    id: pin
    // Shared ScreenshotState.
    required property var capture
    // {serial, file, output, x, y, width, height}
    required property var picture
    screen: Quickshell.screens.find(each => each.name === picture.output) ?? Quickshell.screens[0]
    WlrLayershell.namespace: "quickshell-screenshot-pin"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    mask: Region { item: card }

    Rectangle {
        id: card
        x: pin.picture.x
        y: pin.picture.y
        width: pin.picture.width
        height: pin.picture.height
        color: "transparent"
        Image {
            anchors.fill: parent
            source: "file://" + pin.picture.file
            mipmap: true
            cache: false
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: -border.width
            color: "transparent"
            border.width: hover.hovered ? 2 : 1
            border.color: hover.hovered ? Theme.accent : Appearance.hairline
        }
        HoverHandler {
            id: hover
            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        }
        DragHandler {
            id: drag
            // A corner always stays at hand.
            xAxis.minimum: 60 - card.width
            xAxis.maximum: pin.width - 60
            yAxis.minimum: 40 - card.height
            yAxis.maximum: pin.height - 40
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const factor = Math.max(40 / Math.min(card.width, card.height), Math.min(8 * pin.picture.width / card.width, event.angleDelta.y > 0 ? 1.1 : 1 / 1.1));
                const at = point.position;
                card.x -= at.x * (factor - 1);
                card.y -= at.y * (factor - 1);
                card.width *= factor;
                card.height *= factor;
            }
        }
        Row {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            visible: hover.hovered && !drag.active
            Rectangle {
                width: actions.implicitWidth + 6
                height: actions.implicitHeight + 6
                radius: DesktopStyle.i3 ? 0 : 11
                color: Theme.alpha(Theme.background, .94)
                Row {
                    id: actions
                    anchors.centerIn: parent
                    ToolButton {
                        visible: card.width > 110
                        icon: "content_copy"
                        label: Language.tr("Copiar", "Copy")
                        onClicked: pin.capture.copyFile(pin.picture.file)
                    }
                    ToolButton {
                        icon: "close"
                        label: Language.tr("Quitar", "Remove")
                        onClicked: pin.capture.unpin(pin.picture.serial)
                    }
                }
            }
        }
    }
}
