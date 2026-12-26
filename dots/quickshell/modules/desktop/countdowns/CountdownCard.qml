import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// One countdown at a time; the wheel moves through the rest.
CountdownPanel {
    id: card
    property var items: []
    property int current: 0
    readonly property var item: items[current] || null
    readonly property color tint: Countdowns.ink(item, Appearance.light, Theme.accent)
    width: Math.round(184 * unit)
    height: width

    Row {
        id: heading
        anchors.horizontalCenter: parent.horizontalCenter
        y: 18 * card.unit
        spacing: 6 * card.unit
        CountdownIcon {
            anchors.verticalCenter: parent.verticalCenter
            item: card.item
            font.pixelSize: 19 * card.unit
        }
        CountdownLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 126 * card.unit)
            text: card.item?.name ?? ""
            font.pixelSize: 14 * card.unit
            font.weight: Font.Medium
        }
    }
    CountdownLabel {
        id: number
        objectName: "countdown-number"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        text: Countdowns.count(card.item, Language)
        color: card.tint
        font.pixelSize: Countdowns.digits(68 * card.unit, text)
        font.weight: Font.Medium
    }
    CountdownLabel {
        width: parent.width - 24 * card.unit
        anchors.horizontalCenter: parent.horizontalCenter
        horizontalAlignment: Text.AlignHCenter
        y: 131 * card.unit
        text: Countdowns.caption(card.item, Language)
        color: Theme.muted
        font.pixelSize: 13 * card.unit
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 162 * card.unit
        spacing: 5 * card.unit
        visible: card.items.length > 1 && card.items.length <= 10
        Repeater {
            model: card.items.length
            Rectangle {
                required property int index
                readonly property bool active: index === card.current
                width: (active ? 14 : 5) * card.unit
                height: 5 * card.unit
                radius: height / 2
                color: active ? card.tint : Theme.alpha(Theme.text, .28)
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
    }
}
