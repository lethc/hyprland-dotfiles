pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format
import "../widgets"

// RAM: what is used, what is really available, cache, swap and the
// processes holding the most memory.
MetricPopup {
    id: popup
    kind: "ram"
    title: "RAM"
    symbol: "memory"
    subtitle: readings.total ? Language.tr("Memoria total · ", "Total memory · ") + Format.size(readings.total) : ""
    typicalHeight: 660
    sections: Component {
        Column {
            width: parent.width; spacing: 14
            MetricHeadline {
                width: parent.width
                symbol: "memory"
                percentage: popup.desktop.memory === "—" ? -1 : Number(popup.desktop.memory)
                value: popup.readings.used !== undefined ? Format.size(popup.readings.used) : "—"
                caption: popup.readings.total ? Language.tr("usados de ", "used of ") + Format.size(popup.readings.total) : ""
                detail: popup.readings.available !== undefined ? Format.size(popup.readings.available) + Language.tr(" disponibles", " available") : ""
            }
            MetricChartCard {
                width: parent.width
                title: Language.tr("Historial de uso", "Usage history")
                samples: popup.desktop.metricHistory.ram || []
                footnote: Language.tr("Muestras cada 2 s", "Sampled every 2 s")
            }
            Grid {
                id: facts
                width: parent.width; columns: 2; spacing: 8
                readonly property real cell: (width - spacing) / 2
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Disponible", "Available")
                    value: Format.size(popup.readings.available)
                    detail: Language.tr("Libre más caché recuperable", "Free plus reclaimable cache")
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Libre", "Free")
                    value: Format.size(popup.readings.free)
                    detail: Language.tr("Sin ningún uso", "Not used at all")
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Caché", "Cached")
                    value: Format.size(popup.readings.cached)
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Búferes", "Buffers")
                    value: Format.size(popup.readings.buffers)
                }
            }
            MetricStat {
                width: parent.width
                label: Language.tr("Intercambio (swap)", "Swap")
                value: popup.readings.swapTotal
                    ? Format.size(popup.readings.swapUsed) + " / " + Format.size(popup.readings.swapTotal)
                    : (popup.readings.total ? Language.tr("No configurado", "Not configured") : "—")
                progress: popup.readings.swapTotal ? Format.fraction(popup.readings.swapUsed, popup.readings.swapTotal) : -1
            }
            MetricTitle { text: Language.tr("Procesos que más memoria usan", "Largest processes") }
            Column {
                width: parent.width; spacing: 2
                Repeater {
                    model: popup.readings.processes ?? []
                    ProcessRow {
                        id: proc
                        required property var modelData
                        width: parent.width
                        name: modelData.name
                        value: Format.size(modelData.bytes)
                        progress: Format.fraction(modelData.bytes, popup.readings.total)
                    }
                }
            }
        }
    }
}
