import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// Everything about a word at a glance.
CountdownPanel {
    id: card
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property real pad: 16 * unit
    width: Math.round(284 * unit)
    height: Math.round(164 * unit)

    CountdownLabel {
        x: card.pad
        y: 11 * card.unit
        text: card.word ? Logic.kindLabel(card.word.kind, Language) : ""
        color: Theme.muted
        font.pixelSize: 11 * card.unit
    }
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 9 * card.unit
        y: 5 * card.unit
        WidgetButton {
            objectName: "english-previous"
            unit: card.unit
            symbol: "chevron_left"
            label: Language.tr("Palabra anterior", "Previous word")
            onClicked: card.english.turn(-1)
        }
        WidgetButton {
            objectName: "english-next"
            unit: card.unit
            symbol: "chevron_right"
            label: Language.tr("Otra palabra", "Another word")
            onClicked: card.english.turn(1)
        }
    }
    CountdownLabel {
        objectName: "english-word"
        x: card.pad
        y: 29 * card.unit
        width: parent.width - 2 * x
        text: card.word?.word ?? ""
        font.pixelSize: 22 * card.unit
        font.weight: Font.Medium
    }
    CountdownLabel {
        objectName: "english-ipa"
        x: card.pad
        y: 58 * card.unit
        width: parent.width - 2 * x
        text: card.word?.ipa ?? ""
        color: Theme.accent
        font.pixelSize: 13 * card.unit
    }
    CountdownLabel {
        objectName: "english-meaning"
        x: card.pad
        y: 83 * card.unit
        width: parent.width - 2 * x
        text: Logic.brief(card.word?.meaning ?? "", 36)
        font.pixelSize: 14 * card.unit
    }
    Rectangle {
        visible: !!card.word?.example
        x: card.pad
        y: example.y + 1 * card.unit
        width: 2 * card.unit
        height: example.height - 2 * card.unit
        color: Theme.accent
    }
    EnglishExample {
        id: example
        x: card.pad + 11 * card.unit
        y: 110 * card.unit
        width: parent.width - x - card.pad
        entry: card.word
        font.pixelSize: 13 * card.unit
    }
}
