import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// Every countdown, nearest first.
CountdownPanel {
    id: list
    property var items: []
    property int current: 0
    readonly property int limit: 8
    readonly property int hiddenCount: Math.max(0, items.length - limit)
    width: Math.round(284 * unit)
    height: Math.round(rows.height + 20 * unit)

    Column {
        id: rows
        x: 16 * list.unit
        y: 10 * list.unit
        width: parent.width - 2 * x
        Repeater {
            model: list.items.slice(0, list.limit)
            Item {
                id: row
                required property var modelData
                width: rows.width
                height: 46 * list.unit
                CountdownIcon {
                    id: icon
                    anchors.verticalCenter: parent.verticalCenter
                    item: row.modelData
                    font.pixelSize: 20 * list.unit
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 32 * list.unit
                    width: parent.width - x - days.width - 10 * list.unit
                    CountdownLabel {
                        width: parent.width
                        text: row.modelData.name
                        font.pixelSize: 14 * list.unit
                    }
                    CountdownLabel {
                        width: parent.width
                        text: Countdowns.dayText(row.modelData, Language, false)
                        color: Theme.muted
                        font.pixelSize: 11 * list.unit
                    }
                }
                Column {
                    id: days
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    CountdownLabel {
                        anchors.right: parent.right
                        text: Countdowns.count(row.modelData, Language)
                        color: Countdowns.ink(row.modelData, Appearance.light, Theme.accent)
                        font.pixelSize: 20 * list.unit
                        font.weight: Font.Medium
                    }
                    CountdownLabel {
                        anchors.right: parent.right
                        visible: row.modelData.days < 0
                        text: Language.tr("días atrás", "days ago")
                        color: Theme.muted
                        font.pixelSize: 11 * list.unit
                    }
                }
            }
        }
        CountdownLabel {
            visible: list.hiddenCount > 0
            width: parent.width
            height: 22 * list.unit
            verticalAlignment: Text.AlignVCenter
            text: Language.tr("y " + list.hiddenCount + " más", "and " + list.hiddenCount + " more")
            color: Theme.muted
            font.pixelSize: 11 * list.unit
        }
    }
}
