pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"

// The four gaps a full-screen window with rounded corners leaves on a monitor, filled with the bar's
// material so they read as part of the bar instead of raw wallpaper.
Scope {
    id: corners
    required property var barWindow
    // The bar's colour at its lower edge, and whether it has any material at all.
    required property color fill
    required property bool material
    readonly property bool shown: material && ScreenCornerState.coveredFor(barWindow.screen.name)
    // Wide enough for the corner radius of any window rule (the windows hide the rest).
    readonly property real size: 32

    Variants {
        model: [
            {top: true, left: true},
            {top: true, left: false},
            {top: false, left: true},
            {top: false, left: false}
        ]
        ScreenCorner {
            required property var modelData
            screen: corners.barWindow.screen
            atTop: modelData.top
            atLeft: modelData.left
            size: corners.size
            fill: corners.fill
            shown: corners.shown
            barHeight: corners.barWindow.height
        }
    }
}
