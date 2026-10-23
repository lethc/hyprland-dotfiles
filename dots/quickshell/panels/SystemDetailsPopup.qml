pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PopupWindow {
    id: popup

    required property var barWindow
    property bool battery: false
    property real positionX: 0
    property var readings: ({
            subtitle: Language.t("Cargando…"),
            rows: []
        })

    function refresh() {
        if (!probe.running)
            probe.running = true;
    }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 8
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: Math.min(battery ? 360 : 440, barWindow.screen.height - 80)
    implicitWidth: 320
    visible: false

    onVisibleChanged: if (visible)
        refresh()

    Process {
        id: probe

        command: ["python3", Paths.script("system-details.py"), popup.battery ? "battery" : "system"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    popup.readings = JSON.parse(text);
                } catch (e) {
                    popup.readings = {
                        subtitle: Language.t("No se pudo leer la información del sistema"),
                        rows: []
                    };
                }
            }
        }
    }
    Timer {
        interval: 2000
        repeat: true
        running: popup.visible

        onTriggered: popup.refresh()
    }
    GlassSurface {
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        focus: true
        radius: 12

        Keys.onEscapePressed: popup.visible = false

        Text {
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            text: popup.battery ? Language.t("Batería") : Language.t("Resumen del sistema")
            x: 14
            y: 14
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 12
            color: closeMouse.pressed ? Appearance.pressed : closeMouse.containsMouse ? Appearance.hover : "transparent"
            height: 22
            radius: 7
            width: 22
            y: 12

            Text {
                anchors.centerIn: parent
                color: Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                text: "close"
            }
            MouseArea {
                id: closeMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onClicked: popup.visible = false
            }
        }
        Text {
            id: subtitle

            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 11
            text: popup.readings.subtitle
            textFormat: Text.PlainText
            width: parent.width - 36
            wrapMode: Text.Wrap
            x: 14
            y: 40
        }
        ListView {
            id: metrics

            clip: true
            model: popup.readings.rows
            spacing: 0

            ScrollBar.vertical: ScrollBar {
                id: scroll

                policy: ScrollBar.AsNeeded
                width: 6

                contentItem: Rectangle {
                    color: scroll.pressed ? Theme.muted : Appearance.hairline
                    implicitWidth: 6
                    radius: 3
                }
            }
            delegate: Rectangle {
                id: metric

                required property var modelData

                color: "transparent"
                height: details.implicitHeight + 16
                radius: 0
                width: metrics.width - 12

                Rectangle {
                    anchors.bottom: parent.bottom
                    color: Appearance.divider
                    height: 1
                    width: parent.width
                }
                Column {
                    id: details

                    spacing: 3
                    width: parent.width - 8
                    x: 4
                    y: 8

                    Text {
                        color: Theme.muted
                        font.family: "Google Sans Flex"
                        font.pixelSize: 11
                        text: Language.systemText(metric.modelData.label)
                    }
                    Text {
                        color: Theme.text
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                        text: Language.systemText(metric.modelData.value)
                        textFormat: Text.PlainText
                        width: parent.width
                        wrapMode: Text.Wrap
                    }
                    Rectangle {
                        color: Appearance.divider
                        height: visible ? 3 : 0
                        radius: 2
                        visible: metric.modelData.progress >= 0
                        width: parent.width

                        Rectangle {
                            color: Theme.accent
                            height: 3
                            radius: 2
                            width: parent.width * Math.max(0, Math.min(1, metric.modelData.progress))

                            Behavior on width {
                                NumberAnimation {
                                    duration: 180
                                }
                            }
                        }
                    }
                }
            }

            anchors {
                bottom: parent.bottom
                bottomMargin: 14
                left: parent.left
                leftMargin: 14
                right: parent.right
                rightMargin: 14
                top: subtitle.bottom
                topMargin: 8
            }
        }
    }
}
