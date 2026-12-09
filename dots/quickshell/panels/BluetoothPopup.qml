pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/BluetoothLogic.js" as Logic
import "../widgets"

// Bluetooth: adapter switch, paired devices and, for audio devices, what is wrong with their sound
// and a button that fixes it (reconnect, music profile, default output).
AnimatedPopup {
    id: popup
    required property var barWindow
    required property var bluetooth
    property real positionX: 0
    signal settingsRequested

    readonly property var shown: bluetooth.devices
    readonly property string headline: !bluetooth.powered ? Language.tr("Bluetooth apagado", "Bluetooth is off")
        : bluetooth.problems > 0 ? Language.tr("Un dispositivo está conectado pero sin audio", "A device is connected but has no audio")
        : bluetooth.summary === "connected" ? Language.tr("Todo funciona", "Everything works")
        : Language.tr("Sin dispositivos conectados", "No devices connected")

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(140 + Math.max(1, shown.length) * 92 + (message.text ? 28 : 0), barWindow.screen.height - 140)
    implicitWidth: Math.min(400, barWindow.screen.width - 24)
    visible: false
    onVisibleChanged: if (visible) bluetooth.refresh()

    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.width: 0
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 20; y: 19; width: parent.width - 150
            text: "Bluetooth"
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            elide: Text.ElideRight
        }
        DesktopSwitch {
            x: parent.width - 98; y: 19
            checked: popup.bluetooth.powered
            enabled: !popup.bluetooth.busy
            onToggled: popup.bluetooth.setPowered(checked)
        }
        ChoiceChip {
            x: parent.width - 48; y: 15; width: 28; text: "×"
            onClicked: popup.visible = false
        }
        Text {
            x: 20; y: 50; width: parent.width - 40
            text: popup.headline
            color: popup.bluetooth.problems > 0 ? Theme.orange : Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 12
            elide: Text.ElideRight
        }
        Rectangle { x: 20; y: 76; width: parent.width - 40; height: 1; color: Appearance.divider }
        Flickable {
            id: scrollArea
            x: 16; y: 88; width: parent.width - 32; height: parent.height - y - 56
            clip: true
            contentHeight: list.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                background: Item {}
            }
            Column {
                id: list
                width: scrollArea.width - 8
                spacing: 8
                Text {
                    width: parent.width
                    visible: popup.shown.length === 0
                    text: popup.bluetooth.powered ? Language.tr("No hay dispositivos emparejados.", "No paired devices.") : Language.tr("Enciende Bluetooth para ver tus dispositivos.", "Turn Bluetooth on to see your devices.")
                    color: Theme.muted
                    wrapMode: Text.Wrap
                    font.family: Appearance.uiFont; font.pixelSize: 12
                }
                Repeater {
                    model: popup.shown
                    Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool working: popup.bluetooth.busy && popup.bluetooth.operationMac === modelData.mac
                        readonly property bool problem: ["no-audio", "profile-off", "not-default"].includes(modelData.state)
                        width: list.width
                        height: 84
                        radius: DesktopStyle.i3 ? 0 : 10
                        color: problem ? Qt.alpha(Theme.orange, .14) : Appearance.control
                        Text {
                            x: 12; y: 9; width: parent.width - 24
                            text: row.modelData.name + (row.modelData.battery !== null && row.modelData.battery !== undefined ? "  ·  " + row.modelData.battery + "%" : "")
                            color: Theme.text
                            font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            x: 12; y: 29; width: parent.width - 24
                            text: row.working ? Language.tr("Trabajando…", "Working…") : Logic.stateText(row.modelData.state, Language.tr)
                            color: row.problem ? Theme.orange : Theme.muted
                            font.family: Appearance.uiFont; font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                        Row {
                            x: 12; y: 49; spacing: 8
                            ChoiceChip {
                                visible: row.modelData.canFix
                                enabled: !popup.bluetooth.busy
                                chosen: row.problem
                                text: Logic.actionText(row.modelData, Language.tr)
                                onClicked: popup.bluetooth.repair(row.modelData.mac)
                            }
                            ChoiceChip {
                                visible: row.modelData.connected
                                enabled: !popup.bluetooth.busy
                                text: Language.tr("Desconectar", "Disconnect")
                                onClicked: popup.bluetooth.disconnectDevice(row.modelData.mac)
                            }
                            ChoiceChip {
                                visible: !row.modelData.connected && !row.modelData.audio
                                enabled: !popup.bluetooth.busy
                                text: Language.tr("Conectar", "Connect")
                                onClicked: popup.bluetooth.connectDevice(row.modelData.mac)
                            }
                        }
                    }
                }
            }
        }
        Text {
            id: message
            x: 20; y: parent.height - 52; width: parent.width - 40
            text: Logic.resultText(popup.bluetooth.result, Language.tr)
            color: popup.bluetooth.result && popup.bluetooth.result.ok ? Theme.green : Theme.orange
            font.family: Appearance.uiFont; font.pixelSize: 11
            elide: Text.ElideRight
        }
        ChoiceChip {
            x: 16; y: parent.height - 38
            text: Language.tr("Emparejar dispositivos…", "Pair devices…")
            onClicked: popup.settingsRequested()
        }
    }
}
