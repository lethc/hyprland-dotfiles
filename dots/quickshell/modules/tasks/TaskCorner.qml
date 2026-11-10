pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// Hot corner: a 3 px transparent overlay at the screen's top-right corner.
// Resting the pointer there briefly opens the task panel. It never takes the
// keyboard and is unmapped while a fullscreen window covers the screen.
PanelWindow {
    id: corner
    required property bool suppressed
    signal triggered

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-ticktick-corner"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: 3
    implicitHeight: 3
    visible: !suppressed
    anchors {
        top: true
        right: true
    }

    Item {
        anchors.fill: parent
        HoverHandler {
            id: hover
            onHoveredChanged: hovered ? dwell.restart() : dwell.stop()
        }
    }
    Timer {
        id: dwell
        interval: 140
        onTriggered: if (hover.hovered) corner.triggered()
    }
}
