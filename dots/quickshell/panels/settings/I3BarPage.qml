pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services"
import "../../widgets"

// The i3 style's status line: generic network values for streams and the
// modules shown, with their text. Saved to state/i3-status.json.
SettingsPage {
    id: page
    readonly property var settings: I3StatusState.settings
    readonly property var privacy: Object.assign({}, I3StatusState.defaults.privacy, settings.privacy)
    readonly property var names: ({
            ipv6: [Language.tr("Dirección IPv6", "IPv6 address"), "%ip"],
            cpu_temperature: [Language.tr("Temperatura de la CPU", "CPU temperature"), "%degrees"],
            disk: [Language.tr("Disco libre", "Free disk space"), "%avail %used %total %percentage_avail"],
            wireless: [Language.tr("Wi‑Fi", "Wi‑Fi"), "%quality %essid %ip"],
            ethernet: [Language.tr("Ethernet", "Ethernet"), "%ip %speed"],
            internet: [Language.tr("Conexión a internet", "Internet connection"), "%latency"],
            network_speed: [Language.tr("Velocidad de red", "Network speed"), "%down %up"],
            battery: [Language.tr("Batería", "Battery"), "%status %percentage %remaining"],
            load: [Language.tr("Carga del sistema", "System load"), "%1min %5min %15min"],
            memory: [Language.tr("Memoria", "Memory"), "%used %avail %total %percentage_used"],
            volume: [Language.tr("Volumen", "Volume"), "%volume"],
            tztime: [Language.tr("Fecha y hora", "Date and time"), "%Y %m %d %H %M %S"]
        })

    // A one-line text box that saves when editing ends.
    component Field: Rectangle {
        id: field
        property string value: ""
        property string objectId: ""
        signal committed(string text)
        width: 230
        height: 30
        radius: Appearance.controlRadius
        color: Appearance.control
        border.width: input.activeFocus ? 1 : 0
        border.color: Theme.accent
        TextInput {
            id: input
            objectName: field.objectId
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            text: field.value
            color: Theme.text
            font.family: "DejaVu Sans Mono"
            font.pixelSize: 12
            onEditingFinished: if (text !== field.value) field.committed(text)
        }
    }

    SettingsGroup {
        title: Language.tr("Privacidad para directos", "Privacy for streams")
        detail: Language.tr("Muestra valores genéricos en lugar de tus direcciones y el nombre de tu red", "Shows generic values instead of your addresses and network name")
        SettingsRow {
            title: Language.tr("Ocultar datos de red", "Hide network details")
            detail: Language.tr("Los valores reales nunca llegan a la barra", "The real values never reach the bar")
            DesktopSwitch {
                objectName: "i3-privacy"
                anchors.verticalCenter: parent.verticalCenter
                checked: page.privacy.enabled !== false
                onToggled: I3StatusState.setPrivacy("enabled", checked)
            }
        }
        Repeater {
            model: [
                {key: "ipv6", title: Language.tr("IPv6 mostrada", "Shown IPv6")},
                {key: "ip", title: Language.tr("IP local mostrada", "Shown local IP")},
                {key: "essid", title: Language.tr("Nombre de red mostrado", "Shown network name")}
            ]
            SettingsRow {
                id: stand
                required property var modelData
                title: modelData.title
                enabled: page.privacy.enabled !== false
                opacity: enabled ? 1 : .45
                Field {
                    objectId: "i3-privacy-" + stand.modelData.key
                    value: page.privacy[stand.modelData.key] ?? ""
                    onCommitted: text => I3StatusState.setPrivacy(stand.modelData.key, text.trim())
                }
            }
        }
    }

    SettingsGroup {
        title: Language.tr("Módulos", "Modules")
        detail: Language.tr("Qué muestra la barra i3 y con qué texto; los % se sustituyen por el valor", "What the i3 bar shows and its text; each % is replaced by the value")
        Repeater {
            model: page.settings.modules
            SettingsRow {
                id: module
                required property var modelData
                required property int index
                readonly property string formatKey: modelData.format_up !== undefined ? "format_up" : "format"
                title: page.names[modelData.type]?.[0] ?? modelData.type
                detail: page.names[modelData.type]?.[1] ?? ""
                Field {
                    objectId: "i3-format-" + module.modelData.type
                    enabled: module.modelData.enabled !== false
                    opacity: enabled ? 1 : .45
                    value: module.modelData[module.formatKey] ?? ""
                    onCommitted: text => I3StatusState.setModule(module.index, module.formatKey, text)
                }
                DesktopSwitch {
                    objectName: "i3-module-" + module.modelData.type
                    anchors.verticalCenter: parent.verticalCenter
                    checked: module.modelData.enabled !== false
                    onToggled: I3StatusState.setModule(module.index, "enabled", checked)
                }
            }
        }
    }

    SettingsGroup {
        title: Language.tr("Restablecer", "Reset")
        SettingsRow {
            title: Language.tr("Volver a los valores por defecto", "Back to the defaults")
            detail: I3StatusState.customized ? Language.tr("Se guardan en state/i3-status.json", "Saved in state/i3-status.json") : Language.tr("Usando config/i3-status.json", "Using config/i3-status.json")
            DesktopButton {
                objectName: "i3-reset"
                anchors.verticalCenter: parent.verticalCenter
                enabled: I3StatusState.customized
                text: Language.tr("Restablecer", "Reset")
                onClicked: I3StatusState.reset()
            }
        }
    }
}
