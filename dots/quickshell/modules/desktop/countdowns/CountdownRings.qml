import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// The nearest countdown in a large ring and the next ones in small rings. A
// ring fills from the previous occurrence, or from the day it was created.
CountdownPanel {
    id: rings
    property var items: []
    property int current: 0
    readonly property var item: items[current] || null
    readonly property var rest: items.filter((entry, index) => index !== current).slice(0, 3)
    width: Math.round((rest.length ? 306 : 150) * unit)
    height: Math.round(150 * unit)

    CountdownRing {
        id: big
        x: 16 * rings.unit
        y: 16 * rings.unit
        width: 118 * rings.unit
        height: width
        thickness: 9 * rings.unit
        value: rings.item?.progress ?? 0
        color: Countdowns.ink(rings.item, Appearance.light, Theme.accent)
        Column {
            anchors.centerIn: parent
            CountdownLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Countdowns.count(rings.item, Language)
                font.pixelSize: Countdowns.digits(36 * rings.unit, text)
                font.weight: Font.Medium
            }
            CountdownLabel {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, 80 * rings.unit)
                text: rings.item?.name ?? ""
                color: Theme.muted
                font.pixelSize: 11 * rings.unit
            }
        }
    }
    Column {
        x: 150 * rings.unit
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9 * rings.unit
        Repeater {
            model: rings.rest
            Row {
                id: row
                required property var modelData
                spacing: 10 * rings.unit
                CountdownRing {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32 * rings.unit
                    height: width
                    thickness: 4 * rings.unit
                    value: row.modelData.progress
                    color: Countdowns.ink(row.modelData, Appearance.light, Theme.accent)
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    CountdownLabel {
                        width: 102 * rings.unit
                        text: Countdowns.remaining(row.modelData, Language)
                        font.pixelSize: 13 * rings.unit
                        font.weight: Font.Medium
                    }
                    CountdownLabel {
                        width: 102 * rings.unit
                        text: row.modelData.name
                        color: Theme.muted
                        font.pixelSize: 11 * rings.unit
                    }
                }
            }
        }
    }
}
