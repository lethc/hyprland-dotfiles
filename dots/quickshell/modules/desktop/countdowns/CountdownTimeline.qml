import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// The countdowns in order on a line that starts today. The gaps are even, not
// to scale: days and years would not fit on the same line.
CountdownPanel {
    id: timeline
    property var items: []
    property int current: 0
    // A day already past has no place after "today", unless there is nothing else.
    readonly property var upcoming: items.filter(item => item.days >= 0)
    readonly property var shown: (upcoming.length ? upcoming : items).slice(0, 6)
    readonly property real origin: 42 * unit
    readonly property real step: 118 * unit
    readonly property real lineY: 54 * unit
    width: Math.round(origin + shown.length * step + 24 * unit)
    height: Math.round(114 * unit)

    Rectangle {
        x: timeline.origin
        y: timeline.lineY - height / 2
        width: timeline.shown.length * timeline.step - 36 * timeline.unit
        height: 3 * timeline.unit
        radius: height / 2
        color: Theme.alpha(Theme.text, .22)
    }
    Rectangle {
        x: timeline.origin - width / 2
        y: timeline.lineY - height / 2
        width: 10 * timeline.unit
        height: width
        radius: width / 2
        color: Theme.text
    }
    CountdownLabel {
        x: timeline.origin - width / 2
        y: 68 * timeline.unit
        text: Language.tr("Hoy", "Today")
        color: Theme.muted
        font.pixelSize: 12 * timeline.unit
    }
    Repeater {
        model: timeline.shown
        Item {
            id: mark
            required property var modelData
            required property int index
            readonly property color tint: Countdowns.ink(modelData, Appearance.light, Theme.accent)
            x: timeline.origin + (index + 1) * timeline.step - 36 * timeline.unit - width / 2
            width: 110 * timeline.unit
            height: timeline.height
            CountdownLabel {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                y: 14 * timeline.unit
                text: Countdowns.count(mark.modelData, Language)
                color: mark.tint
                font.pixelSize: 20 * timeline.unit
                font.weight: Font.Medium
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: timeline.lineY - height / 2
                width: 16 * timeline.unit
                height: width
                radius: width / 2
                color: mark.tint
            }
            CountdownLabel {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                y: 68 * timeline.unit
                text: mark.modelData.name
                font.pixelSize: 12 * timeline.unit
            }
            CountdownLabel {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                y: 85 * timeline.unit
                text: Countdowns.dayText(mark.modelData, Language, false)
                color: Theme.muted
                font.pixelSize: 11 * timeline.unit
            }
        }
    }
}
