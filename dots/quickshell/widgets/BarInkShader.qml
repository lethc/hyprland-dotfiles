pragma ComponentBehavior: Bound
import QtQuick

// A layer effect for the sections of a see-through bar: turns over the light/dark of their grey
// text and glyphs (coloured icons stay) so the ink keeps its contrast with the wallpaper.
// `flip` goes from 0 (the theme's ink) to 1 (turned); see core/BarInk.js for when.
ShaderEffect {
    property real flip: 0
    fragmentShader: Qt.resolvedUrl("../assets/shaders/bar-ink.frag.qsb")
}
