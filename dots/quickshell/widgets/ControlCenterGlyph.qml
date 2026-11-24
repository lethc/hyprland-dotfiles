pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Two opposing sliders, matching the compact Control Center menu-bar symbol.
Item {
    id: controls

    property color ink: Theme.text

    implicitWidth: 16
    implicitHeight: 16

    Repeater {
        model: 2

        Rectangle {
            required property int index

            border.color: controls.ink
            border.width: 1
            color: "transparent"
            height: 5
            radius: DesktopStyle.i3 ? 0 : 2.5
            width: 16
            y: index === 0 ? 2 : 9

            Rectangle {
                color: controls.ink
                height: 3
                radius: DesktopStyle.i3 ? 0 : 1.5
                width: 3
                x: parent.index === 0 ? 3 : 10
                y: 1
            }
        }
    }
}
