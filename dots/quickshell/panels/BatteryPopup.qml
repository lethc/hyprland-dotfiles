pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// Battery: charge, health, power draw and the power profile.
AnimatedPopup {
    id: popup
    required property var barWindow
    required property var desktop
    property real positionX: 0
    property var readings: ({subtitle: Language.t("Cargando…"), rows: []})

    function refresh() { if (!probe.running) probe.running = true; }
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(440, barWindow.screen.height - 140)
    implicitWidth: Math.min(380, barWindow.screen.width - 24)
    visible: false
    onVisibleChanged: if (visible) refresh()
    Process {
        id: probe
        command: ["python3", Paths.script("system-details.py"), "battery"]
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
            text: Language.t("Batería")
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
                Loader {
                    width: content.width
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
