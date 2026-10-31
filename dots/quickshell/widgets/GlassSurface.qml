pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Native blur remains compositor-owned. The neutral rim separates glass
// surfaces from matching backgrounds in either theme.
Rectangle {
    id: surface
    color: Appearance.panel
    radius: Appearance.panelRadius
    gradient: DesktopStyle.deepin ? uosGradient : null
    Gradient {
        id: uosGradient
        GradientStop {
            position: 0
            color: Appearance.deepinTop
        }
        GradientStop {
            position: 1
            color: Appearance.deepinBottom
        }
    }
    border.width: 0
    border.color: Appearance.hairline
    SurfaceEdge {
        anchors.fill: parent
        radius: surface.radius
    }
}
