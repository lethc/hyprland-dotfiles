pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format
import "../widgets"

// Disk: free space in GiB first, then every mounted filesystem.
MetricPopup {
    id: popup
    kind: "disk"
    title: Language.tr("Disco", "Disk")
    symbol: "storage"
    refreshInterval: 5000
    typicalHeight: 400
    readonly property var volumes: readings.volumes ?? []
    // The volume the bar module reports: the one holding the home folder.
    readonly property var primary: volumes.find(v => v.home) ?? volumes[0] ?? null
    subtitle: volumes.length ? volumes.length + (volumes.length === 1 ? Language.tr(" volumen montado", " mounted volume") : Language.tr(" volúmenes montados", " mounted volumes")) : ""
    sections: Component {
        Column {
            width: parent.width; spacing: 14
            MetricHeadline {
                width: parent.width
                symbol: "storage"
                percentage: popup.primary ? popup.primary.percentage : -1
                value: popup.primary ? Format.gib(popup.primary.free) : "—"
                caption: popup.primary ? Language.tr("libres en ", "free on ") + popup.primary.mount : Language.tr("Sin datos del disco", "No disk data")
                detail: popup.primary ? Format.gib(popup.primary.used) + " / " + Format.gib(popup.primary.total) + " · " + popup.primary.percentage + "% " + Language.tr("ocupado", "used") : ""
            }
            MetricTitle { text: Language.tr("Volúmenes", "Volumes"); visible: popup.volumes.length > 1 }
            Column {
                width: parent.width; spacing: 8
                Repeater {
                    model: popup.volumes
                    VolumeCard {
                        required property var modelData
                        width: parent.width
                        volume: modelData
                    }
                }
            }
        }
    }
}
