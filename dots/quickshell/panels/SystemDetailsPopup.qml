pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/NetworkRate.js" as Rate
import "../widgets"

AnimatedPopup {
    id: popup
    required property var barWindow
    required property var desktop
    property bool battery: false
    property string selectedMetric: "cpu"
    property real positionX: 0
    property var readings: ({subtitle: Language.t("Cargando…"), rows: []})
    readonly property var summaries: [
        {key: "cpu", label: "CPU"},
        {key: "ram", label: "RAM"},
        {key: "disk", label: Language.tr("Disco", "Disk")},
        {key: "network-speed", label: Language.tr("Red", "Network")}
    ]
    readonly property var activeMetric: summaries.find(item => item.key === selectedMetric) || summaries[0]
    readonly property bool networkSelected: selectedMetric === "network-speed"
    readonly property var downloadHistory: desktop.metricHistory.download || []
    readonly property var uploadHistory: desktop.metricHistory.upload || []

    function percentage(key: string): real {
        if (key === "cpu")
            return desktop.cpu === "—" ? -1 : Number(desktop.cpu);
        if (key === "ram")
            return desktop.memory === "—" ? -1 : Number(desktop.memory);
        return desktop.disk?.percentage ?? -1;
    }

    function refresh() { if (!probe.running) probe.running = true; }
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(battery ? 440 : 640, barWindow.screen.height - 140)
    implicitWidth: Math.min(battery ? 380 : 420, barWindow.screen.width - 24)
    visible: false
    onVisibleChanged: if (visible) refresh()
    Process {
        id: probe
        command: ["python3", Paths.script("system-details.py"), popup.battery ? "battery" : "system"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { popup.readings = JSON.parse(text); }
                catch (e) { popup.readings = {subtitle: Language.t("No se pudo leer la información del sistema"), rows: []}; }
            }
        }
    }
    Timer { interval: 2000; repeat: true; running: popup.visible; onTriggered: popup.refresh() }
    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.width: 0
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 20; y: 19; width: parent.width - 78
            text: popup.battery ? Language.t("Batería") : Language.t("Resumen del sistema")
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            elide: Text.ElideRight
        }
        ChoiceChip {
            x: parent.width - 48; y: 15; width: 28; text: "×"
            onClicked: popup.visible = false
        }
        Text {
            x: 20; y: 50; width: parent.width - 40; height: 32
            text: Language.systemText(popup.readings.subtitle)
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
            textFormat: Text.PlainText
            wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 2
        }
        Rectangle { x: 20; y: 88; width: parent.width - 40; height: 1; color: Appearance.divider }
        Flickable {
            id: scrollArea
            x: 16; y: 101; width: parent.width - 32; height: parent.height - y - 16
            clip: true
            contentHeight: content.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                background: Item {}
            }
            Column {
                id: content
                width: scrollArea.width - 8
                spacing: 14
                Row {
                    id: cards
                    width: parent.width; height: visible ? 118 : 0; spacing: 8
                    visible: !popup.battery
                    Repeater {
                        model: popup.summaries
                        Rectangle {
                            id: summary
                            required property var modelData
                            readonly property bool network: modelData.key === "network-speed"
                            width: (cards.width - (popup.summaries.length - 1) * cards.spacing) / popup.summaries.length
                            height: cards.height
                            radius: DesktopStyle.i3 ? 0 : 12
                            color: popup.selectedMetric === modelData.key ? Appearance.selection : summaryMouse.containsMouse ? Appearance.hover : Appearance.control
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData.label
                            Accessible.checked: popup.selectedMetric === modelData.key
                            Accessible.onPressAction: popup.selectedMetric = modelData.key
                            activeFocusOnTab: true
                            Keys.onReturnPressed: popup.selectedMetric = modelData.key
                            Keys.onSpacePressed: popup.selectedMetric = modelData.key
                            MetricGauge {
                                anchors.horizontalCenter: parent.horizontalCenter; y: 12
                                width: 70; height: 70
                                visible: !summary.network
                                percentage: visible ? popup.percentage(summary.modelData.key) : -1
                            }
                            Column {
                                visible: summary.network
                                anchors.horizontalCenter: parent.horizontalCenter; y: 22
                                width: parent.width - 12
                                spacing: 8
                                Text {
                                    width: parent.width
                                    text: "↓ " + Rate.format(popup.desktop.networkTraffic?.download)
                                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                    color: Theme.accent
                                    font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                                }
                                Text {
                                    width: parent.width
                                    text: "↑ " + Rate.format(popup.desktop.networkTraffic?.upload)
                                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                    color: Theme.cyan
                                    font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter; y: 92
                                text: summary.modelData.label
                                color: Theme.text
                                font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                            }
                            MouseArea {
                                id: summaryMouse
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: popup.selectedMetric = summary.modelData.key
                            }
                        }
                    }
                }
                Column {
                    width: parent.width; height: visible ? implicitHeight : 0; spacing: 8
                    visible: !popup.battery
                    Row {
                        width: parent.width
                        Text {
                            width: parent.width - 100
                            text: popup.networkSelected ? Language.tr("Tráfico de red", "Network traffic")
                                : popup.activeMetric.label + " · " + (popup.selectedMetric === "disk" ? Language.tr("Espacio ocupado", "Space used") : Language.tr("Historial de uso", "Usage history"))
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
                        samples: popup.networkSelected ? popup.downloadHistory : popup.desktop.metricHistory[popup.selectedMetric] || []
                        secondarySamples: popup.networkSelected ? popup.uploadHistory : []
                        maximum: popup.networkSelected ? Rate.ceiling(popup.downloadHistory, popup.uploadHistory) : 100
                        networkUnits: popup.networkSelected
                    }
                    Row {
                        visible: popup.networkSelected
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
                    Text {
                        width: parent.width
                        text: {
                            if (popup.selectedMetric === "disk")
                                return Language.tr("Capacidad utilizada · no actividad de lectura/escritura", "Used capacity · not read/write activity");
                            const sample = Language.tr("Muestras cada 2 s", "Sampled every 2 s");
                            if (!popup.networkSelected)
                                return sample;
                            const iface = popup.desktop.networkTraffic?.interface;
                            return iface ? Language.tr("Interfaz ", "Interface ") + iface + " · " + sample
                                : Language.tr("Sin datos de la interfaz de red", "No network interface data");
                        }
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.family: Appearance.uiFont; font.pixelSize: 10
                    }
                }
                Text {
                    visible: !popup.battery
                    text: Language.tr("Detalles", "Details")
                    color: Theme.text
                    font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
                }
                Loader {
                    width: content.width
                    active: popup.battery
                    sourceComponent: PowerProfilePicker { observing: popup.visible }
                }
                Repeater {
                    model: popup.readings.rows
                    Rectangle {
                        id: detail
                        required property var modelData
                        width: content.width
                        height: detailColumn.implicitHeight + 20
                        radius: DesktopStyle.i3 ? 0 : 10
                        color: Appearance.control
                        Column {
                            id: detailColumn
                            x: 12; y: 10; width: parent.width - 24; spacing: 5
                            Text {
                                text: Language.systemText(detail.modelData.label)
                                color: Theme.muted
                                font.family: Appearance.uiFont; font.pixelSize: 11
                            }
                            Text {
                                width: parent.width
                                text: Language.systemText(detail.modelData.value)
                                textFormat: Text.PlainText; wrapMode: Text.Wrap
                                color: Theme.text
                                font.family: Appearance.uiFont; font.pixelSize: 13
                            }
                            Rectangle {
                                width: parent.width; height: visible ? 3 : 0; radius: DesktopStyle.i3 ? 0 : 2
                                visible: detail.modelData.progress >= 0
                                color: Appearance.hover
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, detail.modelData.progress))
                                    height: 3; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.accent
                                    Behavior on width { NumberAnimation { duration: 180 } }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
