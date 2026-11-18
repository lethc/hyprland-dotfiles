pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

SettingsPage {
    SettingsGroup {
        title: Language.tr("Idioma", "Language")
        SettingsRow {
            title: Language.tr("Idioma de la interfaz", "Interface language")
            detail: Language.tr("Barra, menús, Ajustes y aplicaciones que se abran después", "Bar, menus, Settings and apps opened afterwards")
            SettingsCombo {
                objectName: "language-choice"
                enabled: !Language.busy
                options: [{value: "es", label: "Español"}, {value: "en_GB", label: "English (United Kingdom)"}]
                value: Language.code
                onPicked: v => Language.select(v)
            }
        }
        SettingsRow {
            title: Language.tr("Traducir la terminal", "Translate the terminal")
            detail: Language.tr("Mensajes de los programas de terminal en el idioma elegido", "Terminal program messages in the chosen language")
            DesktopSwitch {
                anchors.verticalCenter: parent.verticalCenter
                enabled: !Language.busy
                checked: Language.translateTerminal
                onToggled: Language.setTerminalTranslation(checked)
            }
        }
    }
    Text {
        visible: Language.error !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: Language.error
        color: Theme.red
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
}
