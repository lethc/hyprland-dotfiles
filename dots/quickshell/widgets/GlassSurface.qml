pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Native blur remains compositor-owned. The neutral rim separates glass
// surfaces from matching backgrounds in either theme.
Rectangle {
    id: surface
    property bool embedded:false
    property real edgeStrength: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? .4 : 1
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
    // i3: a flat panel with the focused-window border instead of a glass rim.
    border.width: DesktopStyle.i3 && !embedded ? 1 : 0
    border.color: DesktopStyle.i3 ? Theme.colors.activeBorder : Appearance.hairline
    SurfaceEdge {
        visible:!surface.embedded
        anchors.fill: parent
        radius: surface.radius
        strength: surface.edgeStrength
        sheen: 1
    }
}
