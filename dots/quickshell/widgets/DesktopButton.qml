pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Button {
    id: control

    property bool primary: false

    bottomPadding: 3
    font.family: "Google Sans Flex"
    font.pixelSize: 12
    implicitHeight: 24
    implicitWidth: Math.max(24, label.implicitWidth + leftPadding + rightPadding)
    leftPadding: 10
    opacity: enabled ? 1 : 0.45
    rightPadding: 10
    topPadding: 3

    background: Rectangle {
        border.color: control.activeFocus || (DesktopStyle.kali && control.primary) ? Theme.accent : DesktopStyle.kali ? Theme.border : Appearance.hairline
        border.width: control.activeFocus || (DesktopStyle.kali && !control.flat) ? 1 : 0
        color: control.primary ? (control.down ? Theme.pressed : control.hovered ? Theme.accentHover : Theme.accent) : control.down ? Appearance.pressed : control.hovered ? Appearance.hover : control.flat ? "transparent" : Appearance.control
        radius: Appearance.controlRadius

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
        id: label

        color: control.primary ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.onAccent) : Theme.text
        elide: Text.ElideRight
        font: control.font
        horizontalAlignment: Text.AlignHCenter
        text: control.text
        verticalAlignment: Text.AlignVCenter
    }
}
