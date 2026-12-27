import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// A word in three lines.
CountdownPanel {
    id: compact
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property real pad: 16 * unit
    readonly property bool long: Logic.long(word?.meaning ?? "")
    signal choosing(var item)
    width: Math.round(284 * unit)
    height: Math.round(84 * unit)

    CountdownLabel {
        id: name
        objectName: "english-word"
        x: compact.pad
        y: 9 * compact.unit
        width: Math.min(implicitWidth, 150 * compact.unit)
        text: compact.word?.word ?? ""
        font.pixelSize: 16 * compact.unit
        font.weight: Font.Medium
    }
    CountdownLabel {
        objectName: "english-ipa"
        x: name.x + name.width + 7 * compact.unit
        anchors.baseline: name.baseline
        width: (lists.visible ? lists.x : next.x) - x - 2 * compact.unit
        text: compact.word?.ipa ?? ""
        color: Theme.accent
        font.pixelSize: 12 * compact.unit
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 9
    }
    WidgetButton {
        id: lists
        objectName: "english-lists"
        visible: (compact.english?.lists?.length ?? 0) > 1
        anchors.right: next.left
        y: next.y
        unit: compact.unit
        symbol: "translate"
        label: Language.tr("Idioma: ", "Language: ") + (compact.english?.list ?? "")
        onClicked: compact.choosing(lists)
    }
    WidgetButton {
        id: next
        objectName: "english-next"
        anchors.right: parent.right
        anchors.rightMargin: 9 * compact.unit
        y: 6 * compact.unit
        unit: compact.unit
        symbol: "chevron_right"
        label: Language.tr("Otra palabra", "Another word")
        onClicked: compact.english.turn(1)
    }
    CountdownLabel {
        objectName: "english-meaning"
        x: compact.pad
        y: 34 * compact.unit
        width: parent.width - 2 * x
        // A definition takes the place of the example too.
        text: compact.long ? compact.word.meaning : Logic.brief(compact.word?.meaning ?? "", 38)
        wrapMode: compact.long ? Text.Wrap : Text.NoWrap
        maximumLineCount: compact.long ? 2 : 1
        font.pixelSize: (compact.long ? 12 : 13) * compact.unit
    }
    EnglishExample {
        visible: !compact.long
        x: compact.pad
        y: 55 * compact.unit
        width: parent.width - 2 * x
        entry: compact.word
        font.pixelSize: 12 * compact.unit
        maximumLineCount: 1
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: 10
    }
}
