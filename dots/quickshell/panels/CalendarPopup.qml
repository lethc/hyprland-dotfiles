pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../widgets"

PopupWindow {
    id: popup
    required property var barWindow
    property real positionX: 0
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 376
    implicitHeight: 452
    color: "transparent"
    grabFocus: true
    visible: false
    CalendarContent { anchors.fill: parent; onCloseRequested: popup.visible = false
        BarReveal { shown: popup.visible }
    }
}
