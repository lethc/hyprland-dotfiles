pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick

// Desktop context menus live on the overlay layer so they stay above windows.
// The surface shares the desktop window's geometry (both respect exclusive
// zones), so menu coordinates need no translation.
PanelWindow {
    id: menu

    property bool opened: false
    property alias rows: view.rows

    function open(x, y) {
        view.origin = Qt.point(x, y);
        view.reset();
        opened = true;
        Qt.callLater(() => view.forceActiveFocus());
    }
    function close() { opened = false; }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-desktop-menu"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    visible: opened
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    DesktopMenuView {
        id: view
        anchors.fill: parent
        focus: true
        onFinished: menu.opened = false
    }
}
