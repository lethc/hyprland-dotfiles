pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/BarInk.js" as Ink

// The Skyline bar as a pane of glass, made of layers because Qt cannot see what is behind the
// window to refract it: the compositor blurs the wallpaper under the bar, a light tint of the
// theme's background sits on it, a soft sheen runs across its upper half like light on a curved
// surface, and its edges have thickness, a bright line where the light catches the top and the
// bottom rim, and a darker one just under it. The shadow it casts on the wallpaper is the strip
// under the bar (modules/bar/BarFadeTail.qml).
Item {
    id: glass
    // The opacity the ink needs behind it over a wallpaper that asks for more (core/BarInk.js).
    property real scrim: 0
    // What the pane is tinted with: the theme's background, or its ink in the dark scheme.
    property color base: Theme.background
    property real tint: Math.min(0.95, Math.max(Ink.glassTint, scrim))
    Behavior on tint {
        NumberAnimation {
            duration: 180
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.alpha(glass.base, Math.min(0.95, glass.tint + 0.06))
            }
            GradientStop {
                position: 1
                color: Theme.alpha(glass.base, Math.max(0, glass.tint - 0.06))
            }
        }
    }
    // Light across the top half, stronger toward the ends, as on a curved pane.
    Rectangle {
        width: parent.width
        height: Math.round(parent.height * 0.55)
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0
                color: Qt.rgba(1, 1, 1, 0.12)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(1, 1, 1, 0)
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Qt.rgba(1, 1, 1, 0.09)
            }
            GradientStop {
                position: 0.22
                color: Qt.rgba(1, 1, 1, 0)
            }
            GradientStop {
                position: 0.78
                color: Qt.rgba(1, 1, 1, 0)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(1, 1, 1, 0.09)
            }
        }
    }
    // The edges: the light line along the top, and the bottom rim with a darker line under it.
    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Qt.rgba(1, 1, 1, 0.22)
    }
    Rectangle {
        y: parent.height - 2
        width: parent.width
        height: 1
        color: Qt.rgba(1, 1, 1, 0.2)
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.rgba(0, 0, 0, 0.2)
    }
}
