pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// sudo password prompt for UpdatesState, centred on the focused monitor over
// a dimmed layer that Hyprland blurs. Esc or Cancel sends nothing and stops
// the upgrade. The typed text is cleared as soon as it is handed over.
PanelWindow {
    id: prompt
    required property var updates
    readonly property bool opened: updates.passwordRequested
    property var targetScreen: null
    readonly property bool i3: DesktopStyle.i3

    function submit() {
        if (!field.text.length) return;
        const value = field.text;
        field.clear();
        prompt.updates.submitPassword(value);
    }
    function cancel() {
        field.clear();
        prompt.updates.cancelPassword();
    }
    onOpenedChanged: {
        if (opened) {
            targetScreen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0];
            Qt.callLater(() => field.forceActiveFocus());
        } else {
            field.clear();
        }
    }

    screen: targetScreen
    visible: reveal.retained
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { width: prompt.opened ? prompt.width : 0; height: prompt.opened ? prompt.height : 0 }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-update-auth"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    OverlayReveal { id: reveal; shown: prompt.opened }

    // Above Hyprland's ignore_alpha (0.2) for quickshell-* layers, so the
    // whole screen behind the prompt is blurred, not only the dialog.
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.42)
        opacity: reveal.progress
    }
    MouseArea {
        anchors.fill: parent
        enabled: prompt.opened
        onClicked: field.forceActiveFocus()
    }
    GlassSurface {
        id: dialog
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -12 * (1 - reveal.progress)
        width: Math.min(420, prompt.width - 32)
        height: content.implicitHeight + 48
        opacity: reveal.progress
        scale: .97 + .03 * reveal.progress
        enabled: prompt.opened
        radius: prompt.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        MouseArea { anchors.fill: parent; onClicked: field.forceActiveFocus() }
        Keys.onEscapePressed: prompt.cancel()

        Column {
            id: content
            x: 24; y: 24; width: parent.width - 48
            spacing: 12
            Row {
                spacing: 12
                Text {
                    text: "lock"
                    color: Theme.accent
                    font.family: "Material Symbols Rounded"; font.pixelSize: 26
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: Language.tr("Contraseña de administrador", "Administrator password")
                    color: Theme.text
                    font.family: Appearance.uiFont; font.pixelSize: 17; font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            Text {
                width: parent.width
                text: Language.tr("Hace falta tu contraseña (sudo) para instalar las actualizaciones de Arch y AUR.",
                    "Your password (sudo) is needed to install the Arch and AUR updates.")
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 12
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width
                visible: prompt.updates.passwordRetry
                text: Language.tr("Contraseña incorrecta. Inténtalo de nuevo.", "Incorrect password. Try again.")
                color: Theme.red
                font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                wrapMode: Text.Wrap
            }
            TextField {
                id: field
                width: parent.width
                implicitHeight: 34
                echoMode: TextInput.Password
                onActiveFocusChanged: if (activeFocus) SecretInput.field = field
                passwordCharacter: "•"
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | Qt.ImhHiddenText
                color: Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 14
                placeholderText: Language.tr("Contraseña", "Password")
                placeholderTextColor: Theme.muted
                selectedTextColor: Theme.onAccent
                selectionColor: Theme.accent
                Accessible.name: Language.tr("Contraseña de administrador", "Administrator password")
                background: Rectangle {
                    color: Appearance.control
                    radius: prompt.i3 ? 0 : 8
                    border.width: 1
                    border.color: field.activeFocus ? Theme.accent : Appearance.hairline
                }
                Keys.onEscapePressed: prompt.cancel()
                onAccepted: prompt.submit()
            }
            Item {
                width: parent.width; height: 30
                Text {
                    anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                    text: Language.tr("Esc cancela la actualización", "Esc cancels the update")
                    color: Theme.muted
                    font.family: Appearance.uiFont; font.pixelSize: 11
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    ChoiceChip {
                        implicitHeight: 30
                        text: Language.tr("Cancelar", "Cancel")
                        onClicked: prompt.cancel()
                    }
                    ChoiceChip {
                        implicitHeight: 30
                        chosen: true
                        enabled: field.text.length > 0
                        text: Language.tr("Actualizar", "Update")
                        onClicked: prompt.submit()
                    }
                }
            }
        }
    }
}
