pragma ComponentBehavior: Bound
import Quickshell.Hyprland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../core"
import "../../widgets"

SettingsPage {
    id: page
    property string confirmDelete: ""
    readonly property bool canChange: !DesktopProfiles.busy && !HyprSettings.pendingMonitor
    readonly property var errorMessages: ({
        name: Language.tr("Introduce un nombre para el perfil.", "Enter a name for the profile."),
        duplicate: Language.tr("Ya existe un perfil con ese nombre.", "A profile with that name already exists."),
        missing: Language.tr("Ese perfil ya no existe.", "That profile no longer exists."),
        topology: Language.tr("Conecta las pantallas de este perfil antes de aplicarlo.", "Connect the displays for this profile before applying it."),
        unsupported: Language.tr("Esta configuración de pantalla no se puede guardar o aplicar.", "These display settings could not be saved or applied."),
        storage: Language.tr("No se pudo leer el archivo de perfiles.", "Could not read the profiles file."),
        "apply-failed": Language.tr("No se pudo aplicar el perfil. Se restauró la distribución anterior.", "Could not apply the profile. The previous arrangement was restored."),
        rollback: Language.tr("No se pudo aplicar el perfil ni restaurar todos los ajustes. Revisa Pantalla.", "Could not apply the profile or fully restore the settings. Check Display."),
        unavailable: Language.tr("No se pudieron consultar o guardar los perfiles.", "Could not read or save the profiles.")
    })

    function save(): void {
        if (canChange && profileName.text.trim()) {
            confirmDelete = "";
            DesktopProfiles.request("save", profileName.text);
        }
    }

    Component.onCompleted: DesktopProfiles.request("list", "")

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "monitoraddedv2" || event.name === "monitorremoved")
                refresh.restart();
        }
    }

    Timer {
        id: refresh
        interval: 300
        onTriggered: {
            if (DesktopProfiles.busy)
                restart();
            else
                DesktopProfiles.request("list", "");
        }
    }

    Connections {
        target: DesktopProfiles
        function onStatusChanged() {
            if (DesktopProfiles.status === "save")
                profileName.clear();
        }
    }

    SettingsGroup {
        title: Language.tr("Guardar distribución", "Save arrangement")
        detail: Language.tr("Guarda la configuración de las pantallas activas y la pantalla asignada a cada espacio de trabajo abierto.",
                            "Save your active displays and the display assigned to each open workspace.")
        RowLayout {
            width: parent.width - 28
            x: 14
            height: 54
            spacing: 8
            TextField {
                id: profileName
                objectName: "desktop-profile-name"
                Layout.fillWidth: true
                enabled: page.canChange
                maximumLength: 48
                placeholderText: Language.tr("Nombre del perfil", "Profile name")
                Accessible.name: placeholderText
                color: Theme.text
                placeholderTextColor: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 13
                selectByMouse: true
                background: Rectangle {
                    radius: DesktopStyle.i3 ? 0 : 8
                    color: Appearance.control
                    border.color: profileName.activeFocus ? Theme.accent : Appearance.divider
                }
                onAccepted: page.save()
            }
            DesktopButton {
                objectName: "desktop-profile-save"
                text: Language.tr("Guardar", "Save")
                enabled: page.canChange && profileName.text.trim() !== ""
                primary: true
                onClicked: page.save()
            }
        }
    }

    SettingsGroup {
        title: Language.tr("Perfiles guardados", "Saved profiles")
        detail: DesktopProfiles.connected.length
            ? Language.tr("Pantallas activas · ", "Active displays · ") + DesktopProfiles.connected.join(", ")
            : ""
        Repeater {
            model: DesktopProfiles.entries
            SettingsRow {
                id: profile
                required property var modelData
                title: modelData.name
                detail: modelData.outputs.join(" + ") + (modelData.compatible ? "" : Language.tr(" · Pantallas distintas", " · Different displays"))
                DesktopButton {
                    text: Language.tr("Aplicar", "Apply")
                    enabled: page.canChange && profile.modelData.compatible
                    onClicked: {
                        page.confirmDelete = "";
                        DesktopProfiles.request("apply", profile.modelData.name);
                    }
                }
                DesktopButton {
                    text: page.confirmDelete === profile.modelData.name
                        ? Language.tr("Confirmar", "Confirm") : Language.tr("Eliminar", "Delete")
                    enabled: page.canChange
                    onClicked: {
                        const name = profile.modelData.name;
                        if (page.confirmDelete === name) {
                            page.confirmDelete = "";
                            DesktopProfiles.request("delete", name);
                        } else {
                            page.confirmDelete = name;
                        }
                    }
                }
            }
        }
    }

    Text {
        width: parent.width
        visible: DesktopProfiles.entries.length === 0 && !DesktopProfiles.busy && !DesktopProfiles.error
        text: Language.tr("Todavía no hay perfiles guardados.", "No saved profiles yet.")
        color: Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 12
    }

    Text {
        width: parent.width
        visible: text !== ""
        text: DesktopProfiles.busy ? Language.tr("Procesando…", "Working…")
            : DesktopProfiles.error ? page.errorMessages[DesktopProfiles.error] || page.errorMessages.unavailable
            : DesktopProfiles.status === "save" ? Language.tr("Perfil guardado.", "Profile saved.")
            : DesktopProfiles.status === "apply" ? Language.tr("Perfil aplicado.", "Profile applied.")
            : DesktopProfiles.status === "delete" ? Language.tr("Perfil eliminado.", "Profile deleted.")
            : ""
        wrapMode: Text.WordWrap
        color: DesktopProfiles.error ? Theme.red : Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 12
    }
}
