pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../core/MetricFormat.js" as Format
import "../widgets"

// CPU: usage now and over two minutes, frequency, temperature, load, each
// thread and the busiest processes.
MetricPopup {
    id: popup
    kind: "cpu"
    title: "CPU"
    symbol: "speed"
    subtitle: readings.model ?? ""
    typicalHeight: 720
    sections: Component {
        Column {
            width: parent.width; spacing: 14
            MetricHeadline {
                width: parent.width
                symbol: "speed"
                percentage: popup.desktop.cpu === "—" ? -1 : Number(popup.desktop.cpu)
                value: popup.desktop.cpu === "—" ? "—" : popup.desktop.cpu + "%"
                caption: popup.readings.threads
                    ? Language.tr("en uso · ", "in use · ") + popup.readings.threads + Language.tr(" hilos", " threads")
                    : Language.tr("en uso", "in use")
                detail: Format.ghz(popup.readings.frequency) + (popup.readings.temperature !== undefined ? " · " + Math.round(popup.readings.temperature) + " °C" : "")
            }
            MetricChartCard {
                width: parent.width
                title: Language.tr("Historial de uso", "Usage history")
                samples: popup.desktop.metricHistory.cpu || []
                footnote: Language.tr("Muestras cada 2 s", "Sampled every 2 s")
            }
            Grid {
                id: facts
                width: parent.width; columns: 2; spacing: 8
                readonly property real cell: (width - spacing) / 2
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Frecuencia", "Frequency")
                    value: Format.ghz(popup.readings.frequency)
                    detail: popup.readings.frequencyLimit ? Language.tr("máx. ", "max ") + Format.ghz(popup.readings.frequencyLimit) : ""
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Temperatura", "Temperature")
                    value: popup.readings.temperature !== undefined ? Math.round(popup.readings.temperature) + " °C" : Language.tr("No informada", "Not reported")
                    progress: popup.readings.temperature !== undefined ? popup.readings.temperature / 100 : -1
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Carga media", "Load average")
                    value: popup.readings.load ? popup.readings.load.map(v => v.toFixed(2)).join(" / ") : "—"
                    detail: Language.tr("1 / 5 / 15 min", "1 / 5 / 15 min")
                }
                MetricStat {
                    width: facts.cell
                    label: Language.tr("Tiempo activo", "Uptime")
                    value: Format.uptime(popup.readings.uptime)
                    detail: popup.readings.governor ? Language.tr("Gobernador: ", "Governor: ") + popup.readings.governor : ""
                }
            }
            MetricTitle { text: Language.tr("Por hilo", "Per thread") }
            Grid {
                id: cores
                width: parent.width; columns: 2; columnSpacing: 16; rowSpacing: 9
                readonly property real cell: (width - columnSpacing) / 2
                Repeater {
                    model: popup.readings.cores ?? []
                    Item {
                        id: core
                        required property var modelData
                        required property int index
                        width: cores.cell; height: 28
                        Text {
                            text: Language.tr("Hilo ", "Thread ") + core.index
                            color: Theme.muted
                            font.family: Appearance.uiFont; font.pixelSize: 11
                        }
                        Text {
                            anchors.right: parent.right
                            text: Format.percent(core.modelData)
                            color: Theme.text
                            font.family: Appearance.uiFont; font.pixelSize: 11; font.bold: true
                        }
                        UsageBar { y: 20; width: parent.width; thickness: 4; progress: core.modelData / 100 }
                    }
                }
            }
            MetricTitle { text: Language.tr("Procesos que más CPU usan", "Busiest processes") }
            Column {
                width: parent.width; spacing: 2
                Repeater {
                    model: popup.readings.processes ?? []
                    ProcessRow {
                        id: busy
                        required property var modelData
                        width: parent.width
                        name: modelData.name
                        value: modelData.percent.toFixed(0) + "%"
                        progress: modelData.percent / 100
                    }
                }
            }
        }
    }
}
