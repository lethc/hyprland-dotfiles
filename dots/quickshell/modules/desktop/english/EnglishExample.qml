import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic

// The example of a word, with the word in the accent color or left out. When it
// does not fit, what is around the word.
Text {
    id: example
    property var entry: null
    property bool blank: false
    property bool entire: false
    // A paragraph before it.
    property string lead: ""
    readonly property var parts: entry?.parts ?? []
    readonly property var shown: {
        const measure = text => metrics.advanceWidth(text), size = metrics.font.pixelSize, most = maximumLineCount;
        // A single line gets smaller before it is cut.
        const room = width * (fontSizeMode === Text.HorizontalFit ? size / Math.min(size, minimumPixelSize) : 1);
        if (entire || width <= 0 || Logic.lines(parts.join(""), room, measure) <= most)
            return parts;
        return Logic.excerpt(parts, text => Logic.lines(text, width, measure) <= most);
    }
    readonly property bool cut: shown.join("") !== parts.join("") || truncated
    text: (lead ? "<b>" + Logic.markup(lead) + "</b>" + (parts.join("") ? "<br><br>" : "") : "") + Logic.sentence({parts: shown}, String(Theme.accent), blank)
    textFormat: Text.StyledText
    color: Theme.muted
    font.family: Appearance.uiFont
    wrapMode: Text.Wrap
    elide: Text.ElideRight
    maximumLineCount: 2
    FontMetrics {
        id: metrics
        font: example.font
    }
}
