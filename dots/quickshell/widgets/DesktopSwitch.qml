pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Switch {
    id: control

    implicitHeight: 22
    implicitWidth: 30
    opacity: enabled ? 1 : 0.45
    padding: 0

    contentItem: Item {}
    indicator: Rectangle {
        border.color: Appearance.hairline
        border.width: DesktopStyle.kali ? 1 : 0
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .6
            visible: !DesktopStyle.kali
        }
        color: control.checked ? Theme.accent : Appearance.pressed
        implicitHeight: 18
        implicitWidth: 30
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 9)
        y: (control.height - height) / 2

        Rectangle {
            border.color: Appearance.hairline
            border.width: 1
            color: Qt.lighter(Theme.mode === "light" ? Theme.background : Theme.text, 1.08)
            height: 14
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 2 : 7)
            width: 14
            x: control.checked ? 14 : 2
            y: 2

            Behavior on x {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
