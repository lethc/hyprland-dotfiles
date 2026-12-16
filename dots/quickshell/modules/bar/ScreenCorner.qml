pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// One wallpaper gap outside a rounded window corner, filled with the bar's material. It sits in
// the bar's own layer namespace, so the compositor blurs it exactly like the bar, and below the
// windows, which cover everything of it but the gap itself.
PanelWindow {
    id: corner
    property bool atTop: true
    property bool atLeft: true
    property real size: 24
    property color fill: "transparent"
    property bool shown: false
    // Where the bar ends, so the top corners start right under it.
    property real barHeight: 0

    visible: shown || fade.opacity > 0
    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.layer: WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: size
    implicitHeight: size
    // Never takes a click: the windows above own the pointer.
    mask: Region {}
    anchors {
        top: corner.atTop
        bottom: !corner.atTop
        left: corner.atLeft
        right: !corner.atLeft
    }
    margins.top: corner.atTop ? corner.barHeight : 0

    Rectangle {
        id: fade
        anchors.fill: parent
        color: corner.fill
        opacity: corner.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 180
            }
        }
    }
}
