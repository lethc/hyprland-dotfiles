pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: toasts

    required property var barWindow
    property bool historyVisible: false
    required property var hub

    WlrLayershell.namespace: "quickshell-notifications"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitHeight: toastColumn.implicitHeight
    implicitWidth: 380
    screen: toasts.barWindow.screen
    visible: toasts.barWindow.isFocused && toasts.hub.toasts.length > 0 && !toasts.historyVisible

    anchors {
        right: true
        top: true
    }
    margins {
        right: 12
        top: toasts.barWindow.height + 12
    }
    Column {
        id: toastColumn

        spacing: 8
        width: 380

        Repeater {
            model: toasts.hub.toasts

            NotificationCard {
                required property var modelData

                notification: modelData
                width: 380
            }
        }
    }
}
