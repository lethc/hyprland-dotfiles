pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../core/BarInk.js" as Ink

// What the Skyline bar's fade (or glass) adds outside the bar: the strip under it, and the gaps
// beside the rounded corners of the windows that reach the corners at the foot of the screen (the
// ones at the top are in the strip).
Scope {
    id: fade
    required property var barWindow
    // The bar's material, and the opacity its text needs behind it.
    required property string material
    required property real scrim
    // The fade's colour (see BarWindow.barTint).
    property color tint: Theme.background
    readonly property bool glass: material === "glass"
    readonly property bool active: glass || material === "gradient"
    // A glass bar casts a shadow of its own strength; the fade follows what the ink needs.
    readonly property real strength: glass ? Ink.glassShadow : Ink.fadeTop(scrim, barWindow.height)

    BarFadeTail {
        screen: fade.barWindow.screen
        shown: fade.active
        shadow: fade.glass
        strength: fade.strength
        tint: fade.tint
        barHeight: fade.barWindow.height
    }
    Variants {
        model: [true, false]
        BarFadeCorner {
            required property bool modelData
            screen: fade.barWindow.screen
            atLeft: modelData
            shown: fade.active && ScreenCornerState.coveredFor(fade.barWindow.screen.name, atLeft ? "left" : "right")
            strength: fade.strength
            tint: fade.tint
        }
    }
}
