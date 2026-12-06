pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format

// One mounted filesystem: free space first, then what is used and the total.
Rectangle {
    id: card
    property var volume: ({})
    readonly property real used: Format.fraction(volume.used, volume.total)
    height: column.implicitHeight + 24
    radius: DesktopStyle.i3 ? 0 : 10
    color: Appearance.control
    Column {
        id: column
        x: 12; y: 12; width: parent.width - 24; spacing: 7
        Row {
            width: parent.width; spacing: 8
            Text {
                width: parent.width - kind.width - parent.spacing
                text: card.volume.mount + (card.volume.system ? "  ·  " + Language.tr("Sistema", "System") : card.volume.home ? "  ·  " + Language.tr("Carpeta personal", "Home folder") : "")
                textFormat: Text.PlainText; elide: Text.ElideMiddle
                color: Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
            }
            Text {
                id: kind
                text: card.volume.type
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 11
            }
        }
        Item {
            width: parent.width; height: free.implicitHeight
            Text {
                id: free
                text: Format.gib(card.volume.free)
                color: Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 22; font.bold: true
            }
            Text {
                anchors.left: free.right; anchors.leftMargin: 6; anchors.baseline: free.baseline
                text: Language.tr("libres", "free")
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 12
            }
        }
        UsageBar { width: parent.width; thickness: 4; progress: card.used }
        Text {
            width: parent.width
            text: Format.size(card.volume.used) + " " + Language.tr("usados", "used") + " · " + Format.size(card.volume.total) + " " + Language.tr("en total", "total") + " · " + (card.volume.percentage ?? "—") + "%"
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
        }
        Text {
            width: parent.width
            text: card.volume.device
            textFormat: Text.PlainText; elide: Text.ElideMiddle
            color: Theme.muted; opacity: .8
            font.family: Appearance.uiFont; font.pixelSize: 10
        }
    }
}
