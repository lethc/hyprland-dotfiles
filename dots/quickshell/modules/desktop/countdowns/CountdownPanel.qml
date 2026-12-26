import QtQuick
import "../../../core"
import "../../../widgets"

// The card behind a style. The desktop layer has no blur of its own, so it is
// more opaque than the bar's glass.
Rectangle {
    property real unit: 1
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20) * unit
    color: Theme.alpha(Theme.background, Appearance.light ? .86 : .80)
    border.width: 1
    border.color: Appearance.hairline
    SurfaceEdge {
        anchors.fill: parent
        radius: parent.radius
        strength: .7
    }
}
