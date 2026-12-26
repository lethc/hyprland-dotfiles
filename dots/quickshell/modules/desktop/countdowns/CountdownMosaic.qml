import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// A tile per countdown, filled with its TickTick colour.
Item {
    id: mosaic
    property var items: []
    property int current: 0
    property real unit: 1
    readonly property var shown: items.slice(0, 9)
    readonly property int columns: shown.length > 4 ? 3 : Math.min(2, Math.max(1, shown.length))
    readonly property int rows: Math.ceil(shown.length / columns)
    readonly property real tile: Math.round(140 * unit)
    readonly property real gap: Math.round(8 * unit)
    readonly property real tileHeight: Math.round(92 * unit)
    width: columns * tile + (columns - 1) * gap
    height: rows * tileHeight + Math.max(0, rows - 1) * gap

    Repeater {
        model: mosaic.shown
        Rectangle {
            id: tile
            required property var modelData
            required property int index
            readonly property int column: index % mosaic.columns
            // The last tile fills what is left of its row.
            readonly property int span: index === mosaic.shown.length - 1 ? mosaic.columns - column : 1
            readonly property color ink: Countdowns.tileInk(modelData.color || String(Theme.accent))
            x: column * (mosaic.tile + mosaic.gap)
            y: Math.floor(index / mosaic.columns) * (mosaic.tileHeight + mosaic.gap)
            width: span * mosaic.tile + (span - 1) * mosaic.gap
            height: mosaic.tileHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 18) * mosaic.unit
            color: modelData.color || Theme.accent
            CountdownIcon {
                id: icon
                x: 12 * mosaic.unit
                y: 10 * mosaic.unit
                item: tile.modelData
                color: tile.ink
                font.pixelSize: 18 * mosaic.unit
            }
            CountdownLabel {
                anchors.verticalCenter: icon.verticalCenter
                x: 35 * mosaic.unit
                width: parent.width - x - 8 * mosaic.unit
                text: tile.modelData.name
                color: tile.ink
                font.pixelSize: 12 * mosaic.unit
                font.weight: Font.Medium
            }
            CountdownLabel {
                id: number
                x: 13 * mosaic.unit
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7 * mosaic.unit
                text: Countdowns.count(tile.modelData, Language)
                color: tile.ink
                font.pixelSize: 32 * mosaic.unit
                font.weight: Font.Medium
            }
            CountdownLabel {
                visible: tile.modelData.days !== 0
                anchors.left: number.right
                anchors.leftMargin: 5 * mosaic.unit
                anchors.baseline: number.baseline
                text: tile.modelData.days < 0 ? Language.tr("días atrás", "days ago") : Countdowns.dayWord(tile.modelData, Language)
                color: tile.ink
                font.pixelSize: 12 * mosaic.unit
            }
        }
    }
}
