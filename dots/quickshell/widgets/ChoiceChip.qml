pragma ComponentBehavior: Bound
import QtQuick
import "../core"

DesktopButton {
    id: chip
    property bool chosen: false
    implicitHeight: 28
    font.bold: chosen
    background: Rectangle {
        radius: 9
        color: chip.down ? Appearance.pressed : chip.chosen ? Appearance.selection : chip.hovered ? Appearance.hover : Appearance.control
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .5
            visible: parent.color.a > 0
        }

        Behavior on color {
            ColorAnimation {
                duration: 100
            }
        }
    }
    contentItem: Text {
        text: chip.text
        font: chip.font
        color: chip.chosen && chip.enabled ? Theme.accent : Theme.text
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
