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
        title: Language.tr("Inglés", "English")
        count: Language.tr(list.words.length + " para hoy", list.words.length + " for today")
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
                    width: Math.min(implicitWidth, row.width - name.x - name.width - list.pad - 8 * list.unit)
                    text: Logic.brief(row.modelData.meaning, 18)
                    color: row.opened ? Theme.text : Theme.muted
                    font.pixelSize: 12 * list.unit
                }
                CountdownLabel {
                    x: list.pad
                    y: 25 * list.unit
                    width: parent.width - 2 * x
                    text: row.modelData.ipa
                    color: Theme.accent
                    font.pixelSize: 12 * list.unit
                }
                EnglishExample {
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
