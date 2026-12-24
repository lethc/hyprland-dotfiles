pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../core"
import "../widgets"
import "../modules/tasks"

// Connects TickTick from the calendar: first run, a rejected token, or changing
// it. The token only goes to the adapter's stdin and is dropped from the field
// as soon as it is sent.
Rectangle {
    id: form

    required property var store
    property bool opened: false

    function focusField() {
        field.forceActiveFocus();
    }
    function submit() {
        if (store.connecting)
            return;
        const token = field.text.trim();
        field.invalid = !token || /\s/.test(token);
        if (field.invalid)
            return;
        field.text = "";  // Do not keep the secret in the input.
        store.connect(token);
    }

    onOpenedChanged: {
        field.text = "";
        field.invalid = false;
    }

    // Only an accepted token closes the form: the process can stop before the
    // reason for a rejection has been read.
    Connections {
        target: form.store
        ignoreUnknownSignals: true
        function onReconnected() {
            form.opened = false;
        }
    }

    visible: opened
    implicitHeight: content.implicitHeight + 20
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 14)
    color: Theme.surface
    border.width: 1
    border.color: Appearance.hairline

    // Clicks on the form never reach the calendar behind it.
    MouseArea {
        anchors.fill: parent
    }
    ColumnLayout {
        id: content
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: form.store.needsToken ? Language.tr("Conecta tu cuenta de TickTick", "Connect your TickTick account")
                : Language.tr("Cambiar el token de TickTick", "Change the TickTick token")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
            font.bold: true
        }
        Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Language.tr("En TickTick web abre Ajustes → Cuenta → API Token, crea un token con lectura y escritura y pégalo aquí. Se guarda en el llavero del sistema y lo comparten Neovim y Obsidian (inkwell).",
                "In TickTick web open Settings → Account → API Token, create a read/write token and paste it here. It is kept in the system keyring, shared with Neovim and Obsidian (inkwell).")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        TaskField {
            id: field
            objectName: "token-field"
            Layout.fillWidth: true
            placeholder: Language.tr("Token de API", "API token")
            input.echoMode: TextInput.Password
            input.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            enabled: !form.store.connecting
            nextItem: connectButton
            previousItem: cancelButton
            onAccepted: form.submit()
            onTextChanged: invalid = false
            Connections {
                target: field.input
                function onActiveFocusChanged() {
                    if (field.input.activeFocus)
                        SecretInput.field = field.input;
                }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.Wrap
            text: form.store.connectError
            color: Theme.red
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        RowLayout {
            Layout.fillWidth: true
            DesktopButton {
                id: cancelButton
                objectName: "token-cancel"
                flat: true
                focusPolicy: Qt.StrongFocus
                text: Language.tr("Cancelar", "Cancel")
                KeyNavigation.tab: field.input
                KeyNavigation.backtab: connectButton
                Keys.onReturnPressed: form.opened = false
                Keys.onEnterPressed: form.opened = false
                onClicked: form.opened = false
            }
            Item {
                Layout.fillWidth: true
            }
            DesktopButton {
                id: connectButton
                objectName: "token-connect"
                primary: true
                focusPolicy: Qt.StrongFocus
                enabled: !form.store.connecting
                text: form.store.connecting ? Language.tr("Comprobando…", "Checking…") : Language.tr("Conectar", "Connect")
                KeyNavigation.tab: cancelButton
                KeyNavigation.backtab: field.input
                Keys.onReturnPressed: form.submit()
                Keys.onEnterPressed: form.submit()
                onClicked: form.submit()
            }
        }
    }
}
