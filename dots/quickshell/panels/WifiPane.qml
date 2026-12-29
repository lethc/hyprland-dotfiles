pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../core"
import "../widgets"

Item {
    id: wifi

    readonly property bool busy: worker.running
    property bool failed: false
    property string message: ""
    property string operation: ""
    property string payload: ""
    property var selected: null
    property var state: ({
            enabled: false,
            adapters: [],
            networks: []
        })

    signal advanced
    signal back
    signal changed

    function enter() {
        selected = null;
        password.clear();
        message = "";
        request("open");
    }
    function request(action, extra) {
        if (busy)
            return;
        operation = action;
        if (action !== "status") {
            message = "";
            failed = false;
        }
        payload = JSON.stringify(Object.assign({
            action: action
        }, extra || {})) + "\n";
        worker.running = true;
    }

    Component.onCompleted: if (visible)
        enter()
    onVisibleChanged: {
        if (visible)
            enter();
        else
            password.clear();
    }

    Timer {
        interval: 8000
        repeat: true
        running: wifi.visible

        onTriggered: wifi.request("status")
    }
    Process {
        id: worker

        command: ["python3", Paths.script("wifi-control.py")]
        stdinEnabled: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.ok) {
                        wifi.state = result.state;
                        if (wifi.selected)
                            wifi.selected = result.state.networks.find(n => n.key === wifi.selected.key) || null;
                        if (wifi.operation !== "status") {
                            wifi.message = "Actualizado";
                            wifi.failed = false;
                            wifi.changed();
                        }
                        if (wifi.operation === "connect")
                            password.clear();
                    } else {
                        wifi.message = result.error;
                        wifi.failed = true;
                    }
                } catch (e) {
                    wifi.message = "No se pudo leer el estado del Wi-Fi. Intenta actualizar.";
                    wifi.failed = true;
                }
            }
        }

        onStarted: {
            write(wifi.payload);
            wifi.payload = "";
        }
    }
    implicitHeight: layout.implicitHeight
    ColumnLayout {
        id: layout
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true

            Btn {
                Accessible.name: Language.t("Volver a ajustes rápidos")
                implicitWidth: 24
                text: "‹"

                onClicked: wifi.back()
            }
            Caption {
                Layout.fillWidth: true
                font.pixelSize: 14
                text: "Wi-Fi"
            }
            DesktopSwitch {
                id: radio

                Accessible.name: "Activar o desactivar Wi-Fi"
                checked: wifi.state.enabled
                enabled: !wifi.busy && wifi.state.adapters.length > 0

                onClicked: wifi.request("toggle", {
                    enabled: !wifi.state.enabled
                })
            }
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.muted
            text: wifi.state.adapters.length === 0 ? Language.t("No hay adaptador inalámbrico") : !wifi.state.enabled ? Language.t("Wi-Fi desactivado") : (wifi.state.networks.find(n => n.connected)?.ssid ? Language.t("Conectado · ") + wifi.state.networks.find(n => n.connected).ssid : Language.t("Sin conexión"))
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true

            Caption {
                Layout.fillWidth: true
                color: Theme.muted
                font.pixelSize: 11
                text: Language.t("Redes conocidas y cercanas")
            }
            Btn {
                enabled: !wifi.busy && wifi.state.enabled
                text: wifi.busy ? Language.t("Procesando…") : Language.t("Actualizar")

                onClicked: wifi.request("scan")
            }
        }
        ListView {
            id: networks

            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.minimumHeight: 90
            // Every row is 44 and its gap 1; past the room there is, the list scrolls.
            Layout.preferredHeight: Math.max(90, count * 45)
            clip: true
            model: wifi.state.enabled ? wifi.state.networks : []
            spacing: 1

            ScrollBar.vertical: ScrollBar {
                id: scroll

                policy: ScrollBar.AsNeeded
                visible: size < 1
                width: 6

                contentItem: Rectangle {
                    color: scroll.pressed ? Theme.muted : Appearance.hairline
                    implicitWidth: 6
                    radius: DesktopStyle.i3 ? 0 : 3
                }
            }
            delegate: Rectangle {
                id: row

                required property var modelData

                border.width: 0
                color: wifi.selected?.key === modelData.key ? Appearance.selection : hover.hovered ? Appearance.hover : "transparent"
                height: 44
                radius: DesktopStyle.i3 ? 0 : 5
                width: networks.width - 10

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }

                HoverHandler {
                    id: hover
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8

                    Text {
                        color: wifi.selected?.key === row.modelData.key ? Theme.selectionInk : Theme.accent
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        text: row.modelData.signal > 70 ? "signal_wifi_4_bar" : row.modelData.signal > 40 ? "network_wifi_3_bar" : row.modelData.signal > 20 ? "network_wifi_2_bar" : "network_wifi_1_bar"
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Caption {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: row.modelData.ssid
                        }
                        Caption {
                            Layout.fillWidth: true
                            color: wifi.selected?.key === row.modelData.key ? Theme.text : Theme.muted
                            elide: Text.ElideRight
                            font.pixelSize: 10
                            text: (row.modelData.connected ? Language.t("Conectada · ") : row.modelData.saved ? Language.t("Guardada · ") : "") + (row.modelData.security && row.modelData.security !== "--" ? row.modelData.security : "Abierta") + " · " + row.modelData.signal + "%"
                        }
                    }
                    Text {
                        color: wifi.selected?.key === row.modelData.key ? Theme.selectionInk : Theme.accent
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        text: row.modelData.connected ? "check" : row.modelData.security && row.modelData.security !== "--" ? "lock" : "lock_open"
                    }
                }
                Button {
                    Accessible.name: row.modelData.ssid
                    anchors.fill: parent
                    enabled: !wifi.busy
                    flat: true
                    text: ""

                    background: Item {
                    }

                    onClicked: {
                        wifi.selected = row.modelData;
                        password.clear();
                        wifi.message = "";
                        wifi.failed = false;
                    }
                }
            }

            Caption {
                anchors.centerIn: parent
                color: Theme.muted
                font.pixelSize: 12
                text: wifi.state.enabled ? Language.t("No se encontraron redes. Pulsa Actualizar.") : Language.t("Activa Wi-Fi para ver las redes.")
                visible: networks.count === 0
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7
            visible: !!wifi.selected

            Caption {
                Layout.fillWidth: true
                color: Theme.accent
                elide: Text.ElideRight
                text: wifi.selected?.ssid || ""
            }
            TextField {
                id: password

                Layout.fillWidth: true
                color: Theme.text
                echoMode: TextInput.Password
                onActiveFocusChanged: if (activeFocus) SecretInput.field = password
                enabled: !wifi.busy
                placeholderText: wifi.selected?.saved ? Language.t("Contraseña guardada (escribe para reemplazarla)") : Language.t("Contraseña de la red")
                placeholderTextColor: Theme.muted
                selectedTextColor: Theme.onAccent
                selectionColor: Theme.accent
                visible: !!wifi.selected && !wifi.selected.connected && !wifi.selected.enterprise && !!wifi.selected.security && wifi.selected.security !== "--" && wifi.selected.security !== "OWE"

                background: Rectangle {
                    border.color: password.activeFocus ? Theme.accent : Appearance.hairline
                    color: Appearance.control
                    radius: DesktopStyle.i3 ? 0 : 5
                }

                onAccepted: if (connect.enabled)
                    connect.clicked()
            }
            Btn {
                id: connect

                Layout.fillWidth: true
                enabled: !wifi.busy && !!wifi.selected && (!password.visible || !!wifi.selected.saved || password.text.length > 0)
                text: wifi.selected?.connected ? Language.t("Desconectar") : wifi.selected?.enterprise && !wifi.selected?.saved ? Language.t("Configurar en ajustes avanzados") : Language.t("Conectar")

                onClicked: {
                    if (wifi.selected.enterprise && !wifi.selected.saved)
                        wifi.advanced();
                    else
                        wifi.request(wifi.selected.connected ? "disconnect" : "connect", {
                            network: wifi.selected,
                            password: password.text
                        });
                    password.clear();
                }
            }
        }
        Caption {
            Layout.fillWidth: true
            color: wifi.failed ? Theme.red : Theme.muted
            font.pixelSize: 12
            text: wifi.busy ? (wifi.operation === "connect" ? Language.t("Conectando…") : wifi.operation === "scan" ? Language.t("Buscando redes cercanas…") : Language.t("Actualizando…")) : wifi.message
            visible: text.length > 0
            wrapMode: Text.Wrap
        }
        Btn {
            Layout.fillWidth: true
            flat: true
            text: Language.t("Ajustes de red…")

            onClicked: wifi.advanced()
        }
    }

    component Btn: DesktopButton {
    }
    component Caption: Text {
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12
        textFormat: Text.PlainText
    }

    BusyCursor { busy: wifi.busy }
}
