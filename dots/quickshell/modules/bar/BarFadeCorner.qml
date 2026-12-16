pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"

// One wallpaper gap outside a rounded window corner at the foot of the screen, filled with the
// bar's fade turned upside down: darkest at the screen's edge, thinning out upwards. It lies
// under the windows, which cover all of it but the gap itself.
PanelWindow {
    id: corner
    property bool atLeft: true
    property real size: 32
    property real strength: 0.5
    property bool shown: false
    property color tint: Theme.background

    visible: shown || fill.opacity > 0
    WlrLayershell.namespace: "quickshell-bar-fade"
    WlrLayershell.layer: WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitWidth: size
    implicitHeight: size
    // Never takes a click: the windows above own the pointer.
    mask: Region {}
    anchors {
        bottom: true
        left: corner.atLeft
        right: !corner.atLeft
    }

    BarFadeFill {
        id: fill
        anchors.fill: parent
        mirror: true
        total: corner.size
        strength: corner.strength
        tint: corner.tint
        opacity: corner.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 180
            }
        }
    }
}
