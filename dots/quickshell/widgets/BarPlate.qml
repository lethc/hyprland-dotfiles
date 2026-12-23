pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The tile every control of the Skyline bar sits on: 18 px tall in a 20 px control. With a
// level (0 to 1) its left part fills up to it, so the tile itself is the gauge.
Rectangle {
    id: plate

    property color base: Appearance.barCell
    property bool hovered: false
    property real level: -1
    property bool pressed: false
    property color tone: Theme.text
    // An alert is the tone alone: over the tile's own grey it turns muddy in a light theme.
    readonly property color filled: Qt.colorEqual(tone, Theme.text) ? Qt.tint(base, Qt.alpha(tone, .30)) : Qt.alpha(tone, .32)

    y: 1
    width: parent.width
    height: parent.height - 2
    radius: 4
    color: level >= 1 ? filled : base
    // One shape with a hard step, not two on top: the fill follows the rounded corners.
    gradient: level > 0 && level < 1 ? ramp : null

    Gradient {
        id: ramp

        orientation: Gradient.Horizontal

        GradientStop { position: 0; color: plate.filled }
        GradientStop { position: Math.max(0, Math.min(.998, plate.level)); color: plate.filled }
        GradientStop { position: Math.max(.001, Math.min(.999, plate.level + .001)); color: plate.base }
        GradientStop { position: 1; color: plate.base }
    }
    Rectangle {
        anchors.fill: parent
        radius: plate.radius
        color: plate.pressed ? Appearance.pressed : plate.hovered ? Appearance.hover : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }
    }
}
