pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

PanelWindow {
    id: toasts

    required property var barWindow
    property bool historyVisible: false
    required property var hub

    WlrLayershell.namespace: "quickshell-notifications"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: toastColumn.implicitHeight
    implicitWidth: Math.min(400, barWindow.screen.width - 24)
    screen: toasts.barWindow.screen
    visible: toasts.barWindow.isFocused && toasts.hub.toasts.length > 0 && !toasts.historyVisible

    anchors {
        right: true
        top: true
    }
    margins {
        right: 12
        top: DesktopStyle.bottom ? 12 : toasts.barWindow.height + 12
    }
    Column {
        id: toastColumn

        spacing: -6
        width: toasts.implicitWidth

        Repeater {
            model: toasts.hub.toasts

            NotificationCard {
                required property var modelData
                required property int index
                z: -index
                notification: modelData
                receivedAt: toasts.hub.receivedAt(modelData)
                now: toasts.hub.now
                width: toastColumn.width
            }
        }
    }
}
