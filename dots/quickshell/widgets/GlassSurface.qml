pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Native blur remains compositor-owned. The neutral rim separates glass
// surfaces from matching backgrounds in either theme.
Rectangle {
    id: surface
    color: Appearance.panel
    radius: Appearance.panelRadius
    border.width: 0
    border.color: Appearance.hairline
    SurfaceEdge {
        anchors.fill: parent
        radius: surface.radius
    }
}
