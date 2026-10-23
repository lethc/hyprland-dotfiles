pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Native layer/popup blur comes from Hyprland. Keep the surface translucent and
// the rim neutral; accent colors belong to selected controls, never every edge.
Rectangle {
    id: surface
    color: Appearance.panel
    radius: Appearance.panelRadius
    border.width: 1
    border.color: Appearance.hairline

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: surface.radius
        anchors.rightMargin: surface.radius
        anchors.topMargin: 1
        height: 1
        color: Appearance.sheen
    }
}
