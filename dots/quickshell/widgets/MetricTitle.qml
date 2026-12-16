pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Heading of a group of readings inside a metric popup.
Text {
    renderType: Text.CurveRendering
    color: Theme.text
    font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
}
