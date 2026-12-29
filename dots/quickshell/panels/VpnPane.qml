pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../core"
import "../widgets"

Item {
    id: pane

    property bool adding: false
    property bool presetChosen: false
    required property var vpn

    signal back
    signal terminalRequested(string mode)

    onVisibleChanged: if (visible) {
        adding = false;
        presetChosen = false;
        vpn.request("status");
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

                onClicked: pane.back()
            }
            Caption {
                Layout.fillWidth: true
                font.pixelSize: 14
                text: "Proton VPN"
            }
            Text {
                color: pane.vpn.active ? Theme.accent : Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                text: pane.vpn.active ? "verified_user" : "shield"
            }
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.muted
            text: pane.vpn.busy && pane.vpn.operation !== "status" ? Language.t("Procesando…") : pane.vpn.known ? (pane.vpn.active ? Language.t("Conectada") : "Desconectada") : Language.t("Estado no disponible")
            wrapMode: Text.Wrap
        }
        Caption {
            Layout.fillWidth: true
            font.pixelSize: 13
            text: pane.vpn.state.location || Language.t("Ubicación no disponible")
            visible: pane.vpn.active
            wrapMode: Text.Wrap
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.muted
            font.pixelSize: 12
            text: (pane.vpn.state.serverId || pane.vpn.state.server) + " · " + pane.vpn.state.protocol
            visible: pane.vpn.active
            wrapMode: Text.Wrap
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.muted
            font.pixelSize: 12
            text: pane.vpn.state.signedIn === true ? Language.t("Cuenta de Proton · Sesión iniciada") : pane.vpn.state.signedIn === false ? Language.t("Cuenta de Proton · Debes iniciar sesión") : Language.t("La cuenta se verificará al conectar.")
        }
        RowLayout {
            Layout.fillWidth: true

            Item {
                Layout.fillWidth: true
            }
            Btn {
                Layout.preferredWidth: 100
                enabled: pane.vpn.known && !pane.vpn.busy && pane.vpn.presets.length > 0
                primary: true
                text: Language.t("Conectar")
                visible: !pane.vpn.active && pane.vpn.state.signedIn !== false

                onClicked: pane.vpn.connect()
            }
            Btn {
                Layout.preferredWidth: 100
                enabled: !pane.vpn.busy
                text: Language.t("Desconectar")
                visible: pane.vpn.active

                onClicked: pane.vpn.request("disconnect")
            }
        }
        RowLayout {
            Layout.fillWidth: true

            Caption {
                Layout.fillWidth: true
                color: Theme.muted
                font.pixelSize: 11
                text: Language.t("Perfiles de conexión")
            }
            Btn {
                enabled: !pane.vpn.busy
                text: pane.adding ? Language.t("Cancelar") : Language.t("+ Añadir")

                onClicked: pane.adding = !pane.adding
            }
        }
        ListView {
            id: list

            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.minimumHeight: 42
            // Every row is 42 and its gap 1; past the room there is, the list scrolls.
            Layout.preferredHeight: Math.max(42, count * 43 - 1)
            clip: true
            model: pane.vpn.presets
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

                required property int index
                required property var modelData

                border.color: "transparent"
                color: pane.vpn.selected === index ? Appearance.selection : "transparent"
                height: 42
                radius: DesktopStyle.i3 ? 0 : 5
                width: list.width - 10

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    width: parent.width - 55
                    x: 10

                    Caption {
                        elide: Text.ElideRight
                        text: row.modelData.name === "Fastest available" ? Language.t("Más rápido disponible") : row.modelData.name
                        width: parent.width
                    }
                    Caption {
                        color: Theme.muted
                        font.pixelSize: 11
                        text: row.modelData.mode === "fastest" ? Language.t("Servidor más rápido disponible") : (row.modelData.mode === "country" ? Language.t("país") : "servidor") + " · " + row.modelData.value
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.rightMargin: 38
                    cursorShape: Qt.PointingHandCursor
                    enabled: !pane.vpn.busy

                    onClicked: {
                        pane.vpn.selected = row.index;
                        pane.presetChosen = true;
                    }
                }
                Btn {
                    Accessible.name: Language.t("Eliminar perfil ") + row.modelData.name
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: !pane.vpn.busy && pane.vpn.presets.length > 1
                    implicitWidth: 30
                    text: "×"

                    onClicked: pane.vpn.request("save", {
                        presets: pane.vpn.presets.filter((p, i) => i !== row.index)
                    })
                }
            }
        }
        Btn {
            Layout.fillWidth: true
            enabled: !pane.vpn.busy
            text: Language.t("Cambiar al perfil seleccionado")
            visible: pane.vpn.active && pane.presetChosen

            onClicked: {
                pane.vpn.connect();
                pane.presetChosen = false;
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            visible: pane.adding

            Field {
                id: presetName

                maximumLength: 60
                placeholderText: Language.t("Nombre del perfil")
            }
            RowLayout {
                Layout.fillWidth: true

                Repeater {
                    model: ["fastest", "country", "server"]

                    Btn {
                        required property string modelData

                        Layout.fillWidth: true
                        text: (mode.value === modelData ? "✓ " : "") + (modelData === "fastest" ? Language.t("más rápido") : modelData === "country" ? Language.t("país") : "servidor")

                        onClicked: mode.value = modelData
                    }
                }
            }
            QtObject {
                id: mode

                property string value: "country"
            }
            Field {
                id: destination

                maximumLength: 50
                placeholderText: mode.value === "country" ? Language.t("Código de país, p. ej. US o CH") : Language.t("ID del servidor, p. ej. US-FREE#111")
                visible: mode.value !== "fastest"
            }
            Btn {
                Layout.fillWidth: true
                enabled: !pane.vpn.busy && presetName.text.trim().length > 0 && (mode.value === "fastest" || (mode.value === "country" ? /^[A-Za-z]{2}$/.test(destination.text.trim()) : /^[A-Za-z0-9-]+#[0-9]+$/.test(destination.text.trim())))
                text: Language.t("Guardar perfil")

                onClicked: {
                    pane.vpn.request("save", {
                        presets: pane.vpn.presets.concat([
                            {
                                name: presetName.text,
                                mode: mode.value,
                                value: destination.text
                            }
                        ])
                    });
                    pane.adding = false;
                    presetName.clear();
                    destination.clear();
                }
            }
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.red
            font.pixelSize: 12
            text: pane.vpn.error
            visible: text.length > 0
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true

            Btn {
                Layout.fillWidth: true
                enabled: !pane.vpn.busy
                text: Language.t("Iniciar sesión…")
                visible: pane.vpn.state.signedIn === false

                onClicked: pane.terminalRequested("signin")
            }
            Btn {
                Layout.fillWidth: true
                enabled: !pane.vpn.busy
                text: Language.t("Actualizar")

                onClicked: pane.vpn.request("status")
            }
        }
        Btn {
            Layout.fillWidth: true
            flat: true
            text: Language.t("Ajustes de VPN…")

            onClicked: pane.terminalRequested("settings")
        }
        Caption {
            Layout.fillWidth: true
            color: Theme.muted
            font.pixelSize: 10
            text: Language.t("Algunas ubicaciones requieren un plan de Proton.")
            wrapMode: Text.Wrap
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
    component Field: TextField {
        id: field

        Layout.fillWidth: true
        color: Theme.text
        placeholderTextColor: Theme.muted
        selectionColor: Theme.accent

        background: Rectangle {
            border.color: field.activeFocus ? Theme.accent : Appearance.hairline
            color: Appearance.control
            radius: DesktopStyle.i3 ? 0 : 5
        }
    }
}
