pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The glass every control of the Skyline bar sits on, 18 px tall in a 20 px control, as the
// bar's theme draws it (Appearance.barLook). In "glass" each control has its own, and one with
// a level (0 to 1) fills up to it. In the others the islands are the glass (BarIslands), and a
// bare plate only shows under the pointer; "islands" draws the level as a line at its foot.
Rectangle {
    id: plate

    // Something on or open, in the accent.
    property bool active: false
    property bool bare: false
    property color fill: "transparent"
    property bool hovered: false
    property real level: -1
    property color outline: "transparent"
    property bool pressed: false
    property color tone: Theme.text
    readonly property bool lined: Appearance.barLook === "islands" && bare && level >= 0
    readonly property real share: bare ? 0 : level
    readonly property color base: active ? Appearance.barActive : fill.a > 0 ? fill : bare ? "transparent" : Appearance.barGlass
    // An alert is the tone alone: over the glass it turns muddy in a light theme.
    readonly property color filled: Qt.colorEqual(tone, Theme.text) ? Qt.tint(base, Qt.alpha(tone, .24)) : Qt.alpha(tone, .32)

    y: 1
    width: parent.width
    height: parent.height - 2
    radius: 9
    border.color: outline.a > 0 ? outline : active ? Appearance.barActiveRim : Appearance.barRim
    border.width: outline.a > 0 || active || !bare ? 1 : 0
    color: share >= 1 ? filled : base
    // One shape with a hard step, not two on top: the fill follows the rounded corners.
    gradient: share > 0 && share < 1 ? ramp : null

    Gradient {
        id: ramp

        orientation: Gradient.Horizontal

        GradientStop { position: 0; color: plate.filled }
        GradientStop { position: Math.max(0, Math.min(.998, plate.share)); color: plate.filled }
        GradientStop { position: Math.max(.001, Math.min(.999, plate.share + .001)); color: plate.base }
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
    Rectangle {
        id: track

        visible: plate.lined
        x: 3
        y: 16
        width: parent.width - 6
        height: 2
        radius: 1
        color: Theme.alpha(Theme.text, .18)

        Rectangle {
            width: Math.max(2, Math.round(track.width * Math.max(0, Math.min(1, plate.level))))
            height: parent.height
            radius: 1
            color: Qt.alpha(plate.tone, .85)
        }
    }
}
