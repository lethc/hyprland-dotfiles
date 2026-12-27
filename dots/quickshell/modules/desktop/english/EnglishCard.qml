pragma ComponentBehavior: Bound
import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// A word at the moment it is in: new, whole and to be read; later its meaning is
// asked; once known, the word itself, from its example. With nothing pending,
// or when the user wants to see the card, the ones already seen. Logic.face says which; the size is always the same.
CountdownPanel {
    id: card
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property var review: english?.review ?? null
    readonly property var counts: review?.counts ?? null
    readonly property string face: english?.face ?? "browse"
    readonly property bool alone: english?.alone ?? false
    readonly property bool whole: !!word && (face === "read" || face === "browse")
    readonly property bool recall: !!word && face === "recall"
    readonly property bool gap: !!word && face === "gap"
    readonly property bool asking: recall || gap
    readonly property bool revealed: asking && (english?.revealed ?? false)
    readonly property bool done: face === "done"
    readonly property string error: english?.reviewError ?? ""
    readonly property int pending: Logic.left(counts)
    readonly property string kind: word ? Logic.kindLabel(word.kind, Language) : ""
    readonly property real pad: 16 * unit
    // A definition takes several lines, and the example what is left.
    readonly property bool long: meaning.long
    readonly property bool tight: long && (whole || revealed)
    readonly property real exampleY: tight ? meaning.y + meaning.contentHeight + 5 * unit : 112 * unit
    readonly property real exampleRoom: (revealed ? 147 : 155) * unit - exampleY
    // A meaning or an example that does not fit is cut, and a click shows both
    // whole in place of the rest until the next one.
    readonly property var texts: [meaning, example, sentence].filter(item => item.visible)
    readonly property bool cut: texts.some(item => item.cut)
    property bool reading: false
    readonly property string asked: (word?.id ?? "") + face
    onAskedChanged: reading = false
    signal choosing(var item)
    function tap(x, y) {
        reading = !reading && cut && texts.some(item => y >= item.y - 3 * unit && y <= item.y + item.height + 3 * unit);
    }
    width: Math.round(284 * unit)
    height: Math.round(196 * unit)

    Item {
        anchors.fill: parent
        visible: !card.reading
        EnglishPicker {
            id: picker
            x: card.pad - 7 * card.unit
            y: 6 * card.unit
            unit: card.unit
            english: card.english
            onClicked: card.choosing(picker)
        }
        CountdownLabel {
            objectName: "english-title"
            x: picker.visible ? picker.x + picker.width + 5 * card.unit : card.pad
            y: 11 * card.unit
            width: tabs.x - x
            text: card.face === "read" ? card.word?.kind === "phrasal" ? Language.tr("Phrasal verb nuevo", "New phrasal verb") : Language.tr("Palabra nueva", "New word")
                : card.alone ? card.kind
                : card.asking ? Language.tr(card.pending === 1 ? "Queda 1" : "Quedan " + card.pending, card.pending + " left")
                : card.pending ? card.kind : Language.tr("Al día", "All done")
            color: Theme.muted
            font.pixelSize: 11 * card.unit
        }
        // The program chooses the view; here the user does.
        Row {
            id: tabs
            anchors.right: parent.right
            anchors.rightMargin: 9 * card.unit
            y: 5 * card.unit
            Repeater {
                model: ["card", "recall", "gap"]
                WidgetButton {
                    required property string modelData
                    readonly property bool usable: modelData === "card" ? card.whole || card.review?.mode === "read" || (card.english?.known?.length ?? 0) > 0
                        : modelData === "recall" || !card.alone && (card.english?.gapable ?? false)
                    objectName: "english-tab-" + modelData
                    unit: card.unit
                    symbol: ({card: "style", recall: "help", gap: "space_bar"})[modelData]
                    label: ({card: Language.tr("Tarjeta", "Card"), recall: Language.tr("Repaso", "Review"), gap: Language.tr("Hueco", "Fill the gap")})[modelData]
                    primary: Logic.tabOf(card.face) === modelData
                    enabled: usable
                    opacity: usable ? 1 : .35
                    onClicked: card.english.choose(modelData)
                }
            }
        }

        // The word and what goes with it: to the left to be read, and in the middle
        // when it is a question.
        CountdownLabel {
            objectName: "english-word"
            visible: card.whole || card.recall
            x: card.pad
            y: (card.tight ? 32 : card.whole || card.revealed ? 36 : 62) * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: card.recall ? Text.AlignHCenter : Text.AlignLeft
            text: card.word?.word ?? ""
            font.pixelSize: 22 * card.unit
            font.weight: Font.Medium
        }
        CountdownLabel {
            objectName: "english-ipa"
            visible: card.whole || card.recall
            x: card.pad
            y: (card.tight ? 59 : card.whole || card.revealed ? 65 : 91) * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: card.recall ? Text.AlignHCenter : Text.AlignLeft
            text: card.word?.ipa ?? ""
            color: Theme.accent
            font.pixelSize: 13 * card.unit
        }
        EnglishMeaning {
            id: meaning
            objectName: "english-meaning"
            visible: card.whole || card.gap || card.revealed
            x: card.pad
            y: (card.gap ? card.long ? 76 : 86 : card.long ? 79 : 88) * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: card.recall ? Text.AlignHCenter : Text.AlignLeft
            meaning: card.word?.meaning ?? ""
            most: card.gap ? 2 : 3
            color: card.gap ? Theme.muted : Theme.text
            size: (card.gap ? 13 : 14) * card.unit
            least: 12 * card.unit
        }
        Rectangle {
            visible: card.whole && example.visible && !!card.word?.example
            x: card.pad
            y: example.y + 1 * card.unit
            width: 2 * card.unit
            height: example.height - 2 * card.unit
            color: Theme.accent
        }
        EnglishExample {
            id: example
            visible: (card.whole || card.recall && card.revealed) && card.exampleRoom > font.pixelSize * 1.2
            x: card.pad + (card.whole ? 11 * card.unit : 0)
            y: card.exampleY
            width: parent.width - x - card.pad
            horizontalAlignment: card.recall ? Text.AlignHCenter : Text.AlignLeft
            entry: card.word
            font.pixelSize: (card.recall || card.tight ? 12 : 13) * card.unit
            maximumLineCount: card.exampleRoom > font.pixelSize * 2.5 ? 2 : 1
        }

        // The gap: the example, the meaning, and at last the word.
        EnglishExample {
            id: sentence
            objectName: "english-sentence"
            visible: card.gap
            x: card.pad
            y: (card.long ? 35 : 40) * card.unit
            width: parent.width - 2 * x
            entry: card.word
            blank: !card.revealed
            color: Theme.text
            font.pixelSize: 15 * card.unit
        }
        CountdownLabel {
            id: answer
            objectName: "english-answer"
            visible: card.gap && card.revealed
            x: card.pad
            y: 114 * card.unit
            width: Math.min(implicitWidth, 150 * card.unit)
            text: card.word?.word ?? ""
            font.pixelSize: 15 * card.unit
            font.weight: Font.Medium
        }
        CountdownLabel {
            visible: answer.visible
            x: answer.x + answer.width + 7 * card.unit
            anchors.baseline: answer.baseline
            width: parent.width - x - card.pad
            text: card.word?.ipa ?? ""
            color: Theme.accent
            font.pixelSize: 12 * card.unit
        }

        // -------------------------------------------------------------- buttons
        WidgetButton {
            objectName: "english-read"
            visible: card.face === "read" && !!card.word
            anchors.horizontalCenter: parent.horizontalCenter
            y: 157 * card.unit
            unit: card.unit
            primary: true
            caption: Language.tr("Leída", "Read")
            label: Language.tr("Leída: preguntármela en unos minutos", "Read: ask me in a few minutes")
            onClicked: card.english.markRead()
        }
        WidgetButton {
            objectName: "english-reveal"
            visible: card.asking && !card.revealed
            anchors.horizontalCenter: parent.horizontalCenter
            y: 157 * card.unit
            unit: card.unit
            caption: card.gap ? Language.tr("Descubrir", "Reveal") : Language.tr("Ver significado", "Show meaning")
            onClicked: card.english.revealed = true
        }
        Row {
            visible: card.revealed
            anchors.horizontalCenter: parent.horizontalCenter
            y: 149 * card.unit
            spacing: 6 * card.unit
            Repeater {
                model: card.review?.choices ?? []
                WidgetButton {
                    required property var modelData
                    objectName: "english-answer-" + modelData.rating
                    width: 60 * card.unit
                    unit: card.unit
                    primary: modelData.rating === 3
                    caption: Logic.ratingLabel(modelData.rating, Language)
                    detail: Logic.waitLabel(modelData, Language)
                    label: caption + ", " + detail
                    onClicked: card.english.mark(modelData.rating)
                }
            }
        }
        WidgetButton {
            objectName: "english-previous"
            visible: card.face === "browse" && !!card.word && (card.english?.known?.length ?? 0) > 1
            x: 9 * card.unit
            y: 157 * card.unit
            unit: card.unit
            symbol: "chevron_left"
            label: Language.tr("Palabra anterior", "Previous word")
            onClicked: card.english.turn(-1)
        }
        WidgetButton {
            objectName: "english-next"
            visible: card.face === "browse" && !!card.word && (card.english?.known?.length ?? 0) > 1
            anchors.right: parent.right
            anchors.rightMargin: 9 * card.unit
            y: 157 * card.unit
            unit: card.unit
            symbol: "chevron_right"
            label: Language.tr("Otra palabra", "Another word")
            onClicked: card.english.turn(1)
        }
        WidgetButton {
            objectName: "english-back"
            visible: card.face === "browse" && !card.alone && card.pending > 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 157 * card.unit
            unit: card.unit
            caption: Language.tr("Volver al repaso", "Back to the review")
            onClicked: card.english.choose("")
        }
        CountdownLabel {
            objectName: "english-wake"
            visible: card.face === "browse" && !card.alone && !card.pending
            x: 40 * card.unit
            y: 163 * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            text: Logic.wakeLabel(card.review?.wake, card.english?.asked ?? 0, Language)
            color: Theme.muted
            font.pixelSize: 12 * card.unit
        }

        // ------------------- nothing left for now, or why nothing can be asked
        Text {
            visible: card.done
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44 * card.unit
            text: card.error ? "error" : "task_alt"
            color: card.error ? Theme.muted : Theme.accent
            font.family: "Material Symbols Rounded"
            font.pixelSize: 34 * card.unit
        }
        Text {
            objectName: "english-done"
            visible: card.done
            x: card.pad
            y: 84 * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: card.error ? 4 : 1
            elide: Text.ElideRight
            text: card.error || Logic.wakeLabel(card.review?.wake, card.english?.asked ?? 0, Language) || Language.tr("Al día", "All done")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: (card.error ? 12 : 15) * card.unit
        }
        CountdownLabel {
            visible: card.done && !card.error && !!card.counts
            x: card.pad
            y: 108 * card.unit
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            text: card.counts ? Language.tr(card.counts.seen + " de " + card.counts.total + " vistas · " + card.counts.learnt + " aprendidas",
                card.counts.seen + " of " + card.counts.total + " seen · " + card.counts.learnt + " learnt") : ""
            color: Theme.muted
            font.pixelSize: 12 * card.unit
        }
        WidgetButton {
            objectName: "english-more"
            visible: card.done && !card.error && !!card.counts && card.counts.seen < card.counts.total
            anchors.horizontalCenter: parent.horizontalCenter
            y: 157 * card.unit
            unit: card.unit
            caption: Language.tr("5 palabras más", "5 more words")
            onClicked: card.english.more()
        }
        // There is more to read.
        Repeater {
            model: [meaning, example, sentence]
            Item {
                id: more
                required property var modelData
                objectName: "english-more-text"
                visible: modelData.visible && modelData.cut
                y: modelData.y
                width: parent.width
                height: modelData.height
                Accessible.role: Accessible.Button
                Accessible.name: Language.tr("Ver el texto entero", "See the whole text")
                Accessible.onPressAction: card.reading = true
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 3 * card.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: "unfold_more"
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 12 * card.unit
                }
            }
        }
    }

    // ------------------------------------------------- the meaning and the example, whole
    CountdownLabel {
        objectName: "english-reading-title"
        visible: card.reading
        x: card.pad
        y: 11 * card.unit
        width: close.x - x
        // The word is not given away.
        text: !card.word ? "" : card.gap && !card.revealed ? Language.tr("Hueco", "Fill the gap") : card.word.word
        color: Theme.muted
        font.pixelSize: 11 * card.unit
    }
    WidgetButton {
        id: close
        objectName: "english-close"
        visible: card.reading
        anchors.right: parent.right
        anchors.rightMargin: 9 * card.unit
        y: 5 * card.unit
        unit: card.unit
        symbol: "close"
        label: Language.tr("Volver a la tarjeta", "Back to the card")
        onClicked: card.reading = false
    }
    EnglishExample {
        objectName: "english-reading"
        visible: card.reading
        x: card.pad
        y: 34 * card.unit
        width: parent.width - 2 * x
        height: 152 * card.unit
        entry: card.word
        entire: true
        lead: card.word?.meaning ?? ""
        blank: card.gap && !card.revealed
        color: Theme.text
        font.pixelSize: 15 * card.unit
        fontSizeMode: Text.Fit
        minimumPixelSize: Math.round(11 * card.unit)
        maximumLineCount: 99
    }
}
