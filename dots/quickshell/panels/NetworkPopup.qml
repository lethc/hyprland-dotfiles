pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format
import "../core/NetworkRate.js" as Rate
import "../widgets"

// Network: live download and upload, two minutes of traffic and the link.
MetricPopup {
    id: popup
    kind: "network"
    title: Language.tr("Red", "Network")
    symbol: "network_check"
    subtitle: desktop.networkTraffic?.interface ? Language.tr("Interfaz ", "Interface ") + desktop.networkTraffic.interface : Language.tr("Sin datos de la interfaz de red", "No network interface data")
    typicalHeight: 560
    readonly property var downloads: desktop.metricHistory.download || []
    readonly property var uploads: desktop.metricHistory.upload || []
    sections: Component {
        Column {
            width: parent.width; spacing: 14
            Row {
                id: rates
                width: parent.width; spacing: 8
                readonly property real cell: (width - spacing) / 2
                MetricStat {
                    width: rates.cell
                    label: Language.tr("↓ Descarga", "↓ Download")
                    value: Rate.format(popup.desktop.networkTraffic?.download)
                }
                MetricStat {
                    width: rates.cell
                    label: Language.tr("↑ Subida", "↑ Upload")
                    value: Rate.format(popup.desktop.networkTraffic?.upload)
                }
            }
            Column {
                width: parent.width; spacing: 8
                Row {
                    width: parent.width
                    Text {
                        width: parent.width - 100
                        text: Language.tr("Tráfico de red", "Network traffic")
                        color: Theme.text
                        font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                    }
                    Text {
                        width: 100; horizontalAlignment: Text.AlignRight
                        text: Language.tr("Últimos 2 min", "Last 2 min")
                        color: Theme.muted
                        font.family: Appearance.uiFont; font.pixelSize: 10
                    }
                }
                UsageChart {
                    width: parent.width; height: 104
                    samples: popup.downloads
                    secondarySamples: popup.uploads
                    maximum: Rate.ceiling(popup.downloads, popup.uploads)
                    networkUnits: true
                }
                Row {
                    spacing: 14
                    Text {
                        text: Language.tr("↓ Descarga", "↓ Download")
                        color: Theme.accent
                        font.family: Appearance.uiFont; font.pixelSize: 11
                    }
                    Text {
                        text: Language.tr("↑ Subida", "↑ Upload")
                        color: Theme.cyan
                        font.family: Appearance.uiFont; font.pixelSize: 11
                    }
                }
            }
            Grid {
                id: facts
                width: parent.width; columns: 2; spacing: 8
                readonly property real cell: (width - spacing) / 2
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Conexión", "Connection")
                    value: popup.readings.interface
                        ? (popup.readings.wireless ? "Wi-Fi" : Language.tr("Cable", "Wired")) + " · " + popup.readings.interface
                        : Language.tr("Sin conexión", "Not connected")
                    detail: popup.readings.state ?? ""
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Velocidad del enlace", "Link speed")
                    value: popup.readings.speed ? Rate.format(popup.readings.speed) : Language.tr("No informada", "Not reported")
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Recibido", "Received")
                    value: Format.size(popup.readings.received)
                    detail: Language.tr("Desde el arranque", "Since boot")
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Enviado", "Sent")
                    value: Format.size(popup.readings.sent)
                    detail: Language.tr("Desde el arranque", "Since boot")
                }
            }
        }
    }
}
