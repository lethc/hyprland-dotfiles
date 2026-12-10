pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A round button below the quick settings, with the same glass as the controls.
ChoiceChip {
    id: chip
    width: 36
    height: 36
    implicitHeight: 36
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : 18
        color: Appearance.panel
        border.width: chip.visualFocus ? 2 : 0
        border.color: Theme.accent
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: chip.down ? Appearance.pressed : chip.hovered ? Appearance.hover : "transparent"
        }
    }
}
