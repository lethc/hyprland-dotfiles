pragma ComponentBehavior: Bound
import QtQuick

// Holds the sections of a see-through bar. While `flip` is above 0 they are drawn through
// BarInkShader, which turns over the light/dark of their grey text and glyphs (coloured icons
// stay), so the ink keeps its contrast with the wallpaper; see core/BarInk.js for when.
Item {
    id: ink

    property real flip: 0
    default property alias content: sections.data

    layer.enabled: flip > 0
    layer.effect: BarInkShader {
        flip: ink.flip
    }

    // Inside a layer Qt paints text with LCD subpixel antialiasing, and the single alpha of
    // the texture turns those colour fringes into halos once the ink is flipped. Text under any
    // opacity below 1 keeps greyscale antialiasing, as it has in the bar's transparent window.
    Item {
        id: sections
        anchors.fill: parent
        opacity: 0.999
    }
}
