pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Edge-to-edge glass keeps the existing bar geometry and compositor blur.
Rectangle {
    id: surface
    property bool editing: false
    implicitHeight: Appearance.barHeight
    gradient: Gradient {
        GradientStop {
            position: 0
            color: Theme.alpha(Theme.background, Appearance.light ? .78 : .76)
        }
        GradientStop {
            position: 1
            color: Appearance.bar
        }
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.accent
        opacity: surface.editing ? .07 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }
    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Theme.alpha(Theme.text, Appearance.light ? .06 : .10)
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: surface.editing ? Theme.alpha(Theme.accent, .8) : Appearance.divider
        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
