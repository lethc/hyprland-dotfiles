pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Native blur remains compositor-owned. The neutral rim separates glass
// surfaces from matching backgrounds in either theme.
Rectangle {
    id: surface
    property bool embedded:false
    property real edgeStrength: DesktopStyle.kali ? .4 : 1
    color: embedded?"transparent":Appearance.panel
    radius: Appearance.panelRadius
    gradient: !embedded && DesktopStyle.deepin ? uosGradient : null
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
        visible:!surface.embedded
        anchors.fill: parent
        radius: surface.radius
        strength: surface.edgeStrength
    }
}
