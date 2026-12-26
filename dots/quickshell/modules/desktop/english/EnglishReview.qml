pragma ComponentBehavior: Bound
import QtQuick
import "../../../core"
import "../../../services/English.js" as Logic
import ".."
import "../countdowns"

// The cards to review today: the meaning waits until it is asked for, and the
// answer decides when the card comes back.
CountdownPanel {
    id: panel
    property var english: null
    readonly property var word: english?.word ?? null
    readonly property var review: english?.review ?? null
    readonly property var counts: review?.counts ?? null
    readonly property string error: english?.reviewError ?? ""
    readonly property bool asking: !!word && !error
    readonly property bool revealed: asking && (english?.revealed ?? false)
    readonly property int pending: Logic.left(counts)
    readonly property real pad: 16 * unit
    width: Math.round(284 * unit)
    height: Math.round(196 * unit)

    WidgetHeader {
        width: parent.width
        unit: panel.unit
        title: Language.tr("Repaso", "Review")
        count: !panel.counts || panel.error ? "" : panel.asking ? Language.tr(panel.pending === 1 ? "Queda 1" : "Quedan " + panel.pending, panel.pending + " left")
            : Language.tr(panel.counts.today + " hoy", panel.counts.today + " today")
        complete: !!panel.counts && !panel.asking && !panel.error
    }
    CountdownLabel {
        objectName: "english-word"
        visible: panel.asking
        x: panel.pad
        y: 38 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: panel.word?.word ?? ""
        font.pixelSize: 22 * panel.unit
        font.weight: Font.Medium
    }
    CountdownLabel {
        objectName: "english-ipa"
        visible: panel.asking
        x: panel.pad
        y: 67 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: panel.word?.ipa ?? ""
        color: Theme.accent
        font.pixelSize: 13 * panel.unit
    }
    CountdownLabel {
        objectName: "english-meaning"
        visible: panel.revealed
        x: panel.pad
        y: 90 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: Logic.brief(panel.word?.meaning ?? "", 36)
        font.pixelSize: 14 * panel.unit
    }
    EnglishExample {
        visible: panel.revealed
        x: panel.pad
        y: 111 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        entry: panel.word
        font.pixelSize: 12 * panel.unit
    }
    WidgetButton {
        objectName: "english-reveal"
        visible: panel.asking && !panel.revealed
        anchors.horizontalCenter: parent.horizontalCenter
        y: 157 * panel.unit
        unit: panel.unit
        caption: Language.tr("Ver significado", "Show meaning")
        onClicked: panel.english.revealed = true
    }
    Row {
        id: answers
        visible: panel.revealed
        anchors.horizontalCenter: parent.horizontalCenter
        y: 149 * panel.unit
        spacing: 6 * panel.unit
        Repeater {
            model: panel.review?.choices ?? []
            WidgetButton {
                required property var modelData
                objectName: "english-answer-" + modelData.rating
                width: 60 * panel.unit
                unit: panel.unit
                primary: modelData.rating === 3
                caption: Logic.ratingLabel(modelData.rating, Language)
                detail: Logic.waitLabel(modelData, Language)
                label: caption + ", " + detail
                onClicked: panel.english.mark(modelData.rating)
            }
        }
    }

    // Nothing left for now, or the reason why there is nothing to show.
    Text {
        visible: !panel.asking
        anchors.horizontalCenter: parent.horizontalCenter
        y: 44 * panel.unit
        text: panel.error ? "error" : "task_alt"
        color: panel.error ? Theme.muted : Theme.accent
        font.family: "Material Symbols Rounded"
        font.pixelSize: 34 * panel.unit
    }
    Text {
        objectName: "english-done"
        visible: !panel.asking
        x: panel.pad
        y: 84 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: panel.error ? 4 : 1
        elide: Text.ElideRight
        text: panel.error || [Language.tr("Al día", "All done"), Logic.wakeLabel(panel.review?.wake, panel.english?.asked ?? 0, Language)].filter(part => part).join(" · ")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: (panel.error ? 12 : 15) * panel.unit
    }
    CountdownLabel {
        visible: !panel.asking && !panel.error && !!panel.counts
        x: panel.pad
        y: 108 * panel.unit
        width: parent.width - 2 * x
        horizontalAlignment: Text.AlignHCenter
        text: panel.counts ? Language.tr(panel.counts.seen + " de " + panel.counts.total + " vistas · " + panel.counts.learnt + " aprendidas",
            panel.counts.seen + " of " + panel.counts.total + " seen · " + panel.counts.learnt + " learnt") : ""
        color: Theme.muted
        font.pixelSize: 12 * panel.unit
    }
    WidgetButton {
        objectName: "english-more"
        visible: !panel.asking && !panel.error && !!panel.counts && panel.counts.seen < panel.counts.total
        anchors.horizontalCenter: parent.horizontalCenter
        y: 157 * panel.unit
        unit: panel.unit
        caption: Language.tr("5 palabras más", "5 more words")
        onClicked: panel.english.more()
    }
}
