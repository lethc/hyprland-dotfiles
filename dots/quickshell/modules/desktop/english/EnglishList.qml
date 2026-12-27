pragma ComponentBehavior: Bound
import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// The words of the day; one of them is open and a click opens another.
CountdownPanel {
    id: list
    property var english: null
    readonly property var words: english?.daily ?? []
    readonly property int open: Math.min(english?.open ?? 0, Math.max(0, words.length - 1))
    readonly property real pad: 16 * unit
    signal choosing(var item)
    width: Math.round(284 * unit)
    height: Math.round((48 + 56 + 27 * Math.max(1, words.length)) * unit)

    function tap(x, y) {
        const row = rows.childAt(x, y - rows.y);
        if (row && row.index !== undefined)
            english.open = row.index;
    }
    WidgetHeader {
        id: header
        width: parent.width
        unit: list.unit
        title: picker.visible ? "" : Language.tr("Vocabulario", "Vocabulary")
        count: Language.tr(list.words.length + " para hoy", list.words.length + " for today")
    }
    EnglishPicker {
        id: picker
        x: list.pad - 7 * list.unit
        anchors.verticalCenter: header.verticalCenter
        anchors.verticalCenterOffset: 2 * list.unit
        unit: list.unit
        size: 15
        english: list.english
        onClicked: list.choosing(picker)
    }
    FontMetrics {
        id: metrics
        font.family: Appearance.uiFont
        font.pixelSize: 12 * list.unit
    }
    Column {
        id: rows
        y: header.height + 1 * list.unit
        width: parent.width
        Repeater {
            model: list.words
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool opened: index === list.open
                // What does not fit beside the word goes under it when open, and
                // the pronunciation takes its place. If it takes several lines,
                // there is no room for the example.
                readonly property real room: width - name.x - name.width - list.pad - 8 * list.unit
                readonly property var fits: text => metrics.advanceWidth(text) <= room - 1
                readonly property bool long: opened && Logic.long(modelData.meaning, fits)
                objectName: "english-row"
                width: list.width
                height: (opened ? 83 : 27) * list.unit
                clip: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.word + ", " + modelData.meaning
                CountdownLabel {
                    id: name
                    x: list.pad
                    y: 4 * list.unit
                    width: Math.min(implicitWidth, 150 * list.unit)
                    text: row.modelData.word
                    font.pixelSize: 14 * list.unit
                    font.weight: Font.Medium
                }
                CountdownLabel {
                    anchors.right: parent.right
                    anchors.rightMargin: list.pad
                    anchors.baseline: name.baseline
                    width: Math.min(implicitWidth, row.room)
                    text: row.long ? row.modelData.ipa : Logic.brief(row.modelData.meaning, row.opened ? row.fits : 18)
                    color: row.long ? Theme.accent : row.opened ? Theme.text : Theme.muted
                    font.pixelSize: 12 * list.unit
                }
                CountdownLabel {
                    id: under
                    x: list.pad
                    y: 25 * list.unit
                    width: parent.width - 2 * x
                    text: row.long ? row.modelData.meaning : row.modelData.ipa
                    wrapMode: row.long ? Text.Wrap : Text.NoWrap
                    maximumLineCount: row.long ? 3 : 1
                    color: row.long ? Theme.text : Theme.accent
                    font.pixelSize: 12 * list.unit
                }
                EnglishExample {
                    visible: !row.long || under.lineCount < 2
                    x: list.pad
                    y: 43 * list.unit
                    width: parent.width - 2 * x
                    entry: row.modelData
                    font.pixelSize: 12 * list.unit
                }
                HoverHandler {
                    enabled: !row.opened
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
