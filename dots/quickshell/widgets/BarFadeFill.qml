pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/BarInk.js" as Ink

// A slice of the Skyline bar's fade (core/BarInk.js): the theme's background, opaque `strength` at the
// screen's edge and thinning out with the distance from it until `total` px, where it is gone.
// The bar draws the first slice, the strip under it (BarFadeTail) the next, and the corners of a
// full-screen window the part that shows beside its rounded edges.
Rectangle {
    id: fill
    // Opacity at the edge, and the distance from the edge at which the fade is gone.
    property real strength: Ink.fadeBase
    property real total: Appearance.barHeight + Ink.fadeReach
    // Distance of this slice's near edge from the screen's edge. With `mirror` the edge is at the
    // slice's bottom (the corners at the foot of the screen) and the fade runs upwards.
    property real from: 0
    property bool mirror: false
    property color tint: Theme.background
    color: "transparent"
    Behavior on strength {
        NumberAnimation {
            duration: 180
        }
    }

    // Several stops: the fade is curved and the gradient only interpolates straight between them.
    function shade(position) {
        const distance = from + (mirror ? 1 - position : position) * height;
        return Theme.alpha(tint, Ink.fadeAlpha(distance, total, strength));
    }
    gradient: Gradient {
        GradientStop {
            position: 0
            color: fill.shade(0)
        }
        GradientStop {
            position: 0.2
            color: fill.shade(0.2)
        }
        GradientStop {
            position: 0.4
            color: fill.shade(0.4)
        }
        GradientStop {
            position: 0.6
            color: fill.shade(0.6)
        }
        GradientStop {
            position: 0.8
            color: fill.shade(0.8)
        }
        GradientStop {
            position: 1
            color: fill.shade(1)
        }
    }
}
