pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../services/InputShowLogic.js" as Logic

// A ring that opens where a click was made on what is being recorded: the accent for the left
// button, orange for the right one. Over everything, and clicks go through it.
PanelWindow {
    id: panel
    // Shared InputShowState.
    required property var state
    // Its screen. The window's own `screen` changes as it is shown, and what is shown depends on this.
    required property var output
    readonly property var area: state.areaOf(output)
    screen: output
    property int serial: 0

    WlrLayershell.namespace: "quickshell-recorder-clicks"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    anchors { left: true; right: true; top: true; bottom: true }
    visible: !!area && state.clicks

    Connections {
        target: panel.state
        function onClicked(button, x, y) {
            const localX = x - panel.output.x, localY = y - panel.output.y;
            if (!Logic.inside(panel.area, localX, localY))
                return;
            // A few rings, used in turn: quick clicks overlap.
            const ring = rings.itemAt(panel.serial++ % rings.count);
            ring.x = localX;
            ring.y = localY;
            ring.tone = button === "left" ? Theme.accent : button === "right" ? Theme.orange : Theme.text;
            ring.open.restart();
        }
    }
    Repeater {
        id: rings
        model: 4
        Item {
            id: ring
            property color tone: Theme.accent
            property real reach: 0
            property alias open: opening
            objectName: "ring"
            opacity: 0
            Rectangle {
                anchors.centerIn: parent
                width: 24 + 44 * ring.reach
                height: width
                radius: width / 2
                color: Theme.alpha(ring.tone, .28)
                border.width: 4
                border.color: ring.tone
            }
            ParallelAnimation {
                id: opening
                NumberAnimation { target: ring; property: "reach"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
                SequentialAnimation {
                    PropertyAction { target: ring; property: "opacity"; value: 1 }
                    PauseAnimation { duration: 180 }
                    NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 240 }
                }
            }
        }
    }
}
