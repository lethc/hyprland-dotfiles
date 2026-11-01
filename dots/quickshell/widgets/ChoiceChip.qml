pragma ComponentBehavior: Bound
import QtQuick
import "../core"

DesktopButton {
    id: chip
    property bool chosen: false
    implicitHeight: 28
    font.bold: chosen
    background: Rectangle {
        radius: DesktopStyle.kali ? Appearance.controlRadius : DesktopStyle.deepin ? 6 : 9
        border.width: DesktopStyle.kali ? 1 : 0
        border.color: DesktopStyle.kali ? (chip.activeFocus || chip.chosen ? Theme.accent : Theme.border) : "transparent"
        color: chip.down ? Appearance.pressed : chip.chosen ? (DesktopStyle.deepin || DesktopStyle.kali ? Theme.accent : Appearance.selection) : chip.hovered ? Appearance.hover : Appearance.control
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .5
            visible: !DesktopStyle.kali && parent.color.a > 0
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
        color: chip.chosen && chip.enabled ? (DesktopStyle.kali ? Appearance.menuAccentInk : DesktopStyle.deepin ? Theme.onAccent : Theme.accent) : Theme.text
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
