pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../core/BarInk.js" as Ink

// What the Skyline bar's fade adds outside the bar: the strip under it, and the gaps beside the
// rounded corners of a window that fills the screen (the two at the foot of the screen; the ones
// at the top are in the strip).
Scope {
    id: fade
    required property var barWindow
    // Whether the bar is a fade at all, and the opacity its text needs behind it.
    required property bool active
    required property real scrim
    readonly property real strength: Ink.fadeTop(scrim, barWindow.height)

    BarFadeTail {
        screen: fade.barWindow.screen
        shown: fade.active
        strength: fade.strength
        barHeight: fade.barWindow.height
    }
    Variants {
        model: [true, false]
        BarFadeCorner {
            required property bool modelData
            screen: fade.barWindow.screen
            atLeft: modelData
            shown: fade.active && ScreenCornerState.coveredFor(fade.barWindow.screen.name)
            strength: fade.strength
        }
    }
}
