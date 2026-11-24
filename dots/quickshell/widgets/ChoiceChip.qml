pragma ComponentBehavior: Bound
import QtQuick
import "../core"

DesktopButton {
    id: chip
    property bool chosen: false
    implicitHeight: 28
    font.bold: chosen
    // Set on the button itself so its width is measured in the same font.
    font.family: Appearance.uiFont
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? Appearance.controlRadius : DesktopStyle.deepin ? 6 : 9
        border.width: DesktopStyle.kali || DesktopStyle.i3 ? 1 : 0
        border.color: DesktopStyle.i3 ? (chip.chosen ? DesktopStyle.i3Colors.focused.border : DesktopStyle.i3Colors.inactive.border) : DesktopStyle.kali ? (chip.activeFocus || chip.chosen ? Theme.accent : Theme.border) : "transparent"
        color: chip.down ? Appearance.pressed : DesktopStyle.i3 ? (chip.chosen ? Appearance.uiSelection : chip.hovered ? Appearance.uiHover : Appearance.uiControl) : chip.chosen ? (DesktopStyle.deepin || DesktopStyle.kali ? Theme.accent : Appearance.selection) : chip.hovered ? Appearance.hover : Appearance.control
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .5
            visible: !DesktopStyle.kali && !DesktopStyle.i3 && parent.color.a > 0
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
        color: DesktopStyle.i3 ? (chip.chosen && chip.enabled ? Appearance.uiAccent : Appearance.uiText) : chip.chosen && chip.enabled ? (DesktopStyle.kali ? Appearance.menuAccentInk : DesktopStyle.deepin ? Theme.onAccent : Theme.accent) : Theme.text
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
