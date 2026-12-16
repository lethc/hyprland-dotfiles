pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../core/BarInk.js" as Ink
import "../../widgets"

// The rest of the bar's fade, under it: a strip of the same gradient that runs on below the bar's
// edge until the wallpaper is bare, so the bar has no edge to speak of. (Under a glass bar it is
// the soft shadow the glass casts, starting at its own strength.) It lies under the
// windows, which cover all of it but what shows beside the rounded corners of a window that
// fills the screen. Its namespace is not the bar's, so the compositor never blurs it.
PanelWindow {
    id: tail
    property bool shown: false
    property real strength: Ink.fadeBase
    property bool shadow: false
    property color tint: Theme.background
    // Where the bar ends and the strip begins.
    property real barHeight: Appearance.barHeight

    visible: shown || fill.opacity > 0
    WlrLayershell.namespace: "quickshell-bar-fade"
    WlrLayershell.layer: WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    implicitHeight: Ink.fadeReach
    // Never takes a click: whatever is underneath, or the windows above, own the pointer.
    mask: Region {}
    anchors {
        top: true
        left: true
        right: true
    }
    margins.top: tail.barHeight

    BarFadeFill {
        id: fill
        anchors.fill: parent
        from: tail.shadow ? 0 : tail.barHeight
        total: tail.shadow ? Ink.fadeReach : tail.barHeight + Ink.fadeReach
        strength: tail.strength
        tint: tail.tint
        opacity: tail.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 180
            }
        }
    }
}
