import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// A card to review: the meaning waits until it is asked for, and the ones that
// were missed come back sooner.
CountdownPanel {
    id: review
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property bool revealed: english?.revealed ?? false
    readonly property int done: english?.reviewed ?? 0
    readonly property real pad: 16 * unit
    width: Math.round(284 * unit)
    height: Math.round(196 * unit)

    WidgetHeader {
        width: parent.width
        unit: review.unit
        title: Language.tr("Repaso", "Review")
        count: review.done > Logic.GOAL ? Language.tr(review.done + " hoy", review.done + " today")
            : Language.tr(review.done + " de " + Logic.GOAL, review.done + " of " + Logic.GOAL)
        complete: review.done >= Logic.GOAL
    }
    CountdownLabel {
        objectName: "english-word"
        x: review.pad
        y: 38 * review.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: review.word?.word ?? ""
        font.pixelSize: 22 * review.unit
        font.weight: Font.Medium
    }
    CountdownLabel {
        objectName: "english-ipa"
        x: review.pad
        y: 67 * review.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: review.word?.ipa ?? ""
        color: Theme.accent
        font.pixelSize: 13 * review.unit
    }
    CountdownLabel {
        objectName: "english-meaning"
        visible: review.revealed
        x: review.pad
        y: 93 * review.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: Logic.brief(review.word?.meaning ?? "", 36)
        font.pixelSize: 14 * review.unit
    }
    EnglishExample {
        visible: review.revealed
        x: review.pad
        y: 115 * review.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        entry: review.word
        font.pixelSize: 12 * review.unit
    }
    WidgetButton {
        objectName: "english-reveal"
        visible: !review.revealed
        anchors.horizontalCenter: parent.horizontalCenter
        y: 157 * review.unit
        unit: review.unit
        caption: Language.tr("Ver significado", "Show meaning")
        onClicked: review.english.revealed = true
    }
    Row {
        visible: review.revealed
        anchors.horizontalCenter: parent.horizontalCenter
        y: 157 * review.unit
        spacing: 8 * review.unit
        WidgetButton {
            objectName: "english-again"
            unit: review.unit
            caption: Language.tr("Otra vez", "Again")
            onClicked: review.english.mark(false)
        }
        WidgetButton {
            objectName: "english-known"
            unit: review.unit
            primary: true
            caption: Language.tr("La sabía", "I knew it")
            onClicked: review.english.mark(true)
        }
    }
}
