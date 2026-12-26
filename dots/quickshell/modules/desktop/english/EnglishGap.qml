import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// The example without its word, to guess it from the meaning.
CountdownPanel {
    id: gap
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property bool revealed: english?.revealed ?? false
    readonly property real pad: 16 * unit
    width: Math.round(284 * unit)
    height: Math.round(148 * unit)

    CountdownLabel {
        x: gap.pad
        y: 11 * gap.unit
        text: Language.tr("¿Qué falta?", "What is missing?")
        color: Theme.muted
        font.pixelSize: 11 * gap.unit
    }
    WidgetButton {
        objectName: "english-next"
        anchors.right: parent.right
        anchors.rightMargin: 9 * gap.unit
        y: 5 * gap.unit
        unit: gap.unit
        symbol: "chevron_right"
        label: Language.tr("Otra frase", "Another sentence")
        onClicked: gap.english.turn(1)
    }
    EnglishExample {
        objectName: "english-sentence"
        x: gap.pad
        y: 34 * gap.unit
        width: parent.width - 2 * x
        entry: gap.word
        blank: !gap.revealed
        color: Theme.text
        font.pixelSize: 15 * gap.unit
    }
    CountdownLabel {
        objectName: "english-meaning"
        x: gap.pad
        y: 82 * gap.unit
        width: parent.width - 2 * x
        text: Logic.brief(gap.word?.meaning ?? "", 38)
        color: Theme.muted
        font.pixelSize: 13 * gap.unit
    }
    WidgetButton {
        objectName: "english-reveal"
        visible: !gap.revealed
        x: gap.pad
        y: 109 * gap.unit
        unit: gap.unit
        caption: Language.tr("Descubrir", "Reveal")
        onClicked: gap.english.revealed = true
    }
    CountdownLabel {
        id: answer
        objectName: "english-word"
        visible: gap.revealed
        x: gap.pad
        y: 111 * gap.unit
        width: Math.min(implicitWidth, 150 * gap.unit)
        text: gap.word?.word ?? ""
        font.pixelSize: 15 * gap.unit
        font.weight: Font.Medium
    }
    CountdownLabel {
        visible: gap.revealed
        x: answer.x + answer.width + 7 * gap.unit
        anchors.baseline: answer.baseline
        width: parent.width - x - gap.pad
        text: gap.word?.ipa ?? ""
        color: Theme.accent
        font.pixelSize: 12 * gap.unit
    }
}
