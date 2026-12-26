import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic

// The example of a word, with the word in the accent color or left out.
Text {
    property var entry: null
    property bool blank: false
    text: Logic.sentence(entry, String(Theme.accent), blank)
    textFormat: Text.StyledText
    color: Theme.muted
    font.family: Appearance.uiFont
    wrapMode: Text.Wrap
    elide: Text.ElideRight
    maximumLineCount: 2
}
