import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import "../countdowns"

// The meaning of a word: in one line, a little smaller if needed, or shortened;
// a definition that does not fit even so takes `most` lines.
CountdownLabel {
    id: label
    property string meaning: ""
    property real size: 14
    property real least: 12
    property int most: 3
    readonly property var fits: {
        const room = width - 1, font = metrics.font.pixelSize;
        return text => font > 0 && metrics.advanceWidth(text) <= room;
    }
    readonly property bool long: Logic.long(meaning, fits)
    readonly property bool cut: truncated || text !== meaning
    text: long ? meaning : Logic.brief(meaning, fits)
    wrapMode: long ? Text.Wrap : Text.NoWrap
    maximumLineCount: long ? most : 1
    font.pixelSize: long ? least : size
    fontSizeMode: long ? Text.FixedSize : Text.HorizontalFit
    minimumPixelSize: Math.floor(least)
    FontMetrics {
        id: metrics
        font.family: label.font.family
        font.pixelSize: Math.floor(label.least)
    }
}
