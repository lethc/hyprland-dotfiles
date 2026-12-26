import QtQuick
import "../../../core"

// Text of a countdown style: one line, cut with "…" when it does not fit.
Text {
    color: Theme.text
    font.family: Appearance.uiFont
    elide: Text.ElideRight
    maximumLineCount: 1
    textFormat: Text.PlainText
}
