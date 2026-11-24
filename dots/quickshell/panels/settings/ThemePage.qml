pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "../../core/DesktopStyles.js" as Styles

SettingsPage {
    id: page
    readonly property var styles: Styles.catalog(Language.english)
    SettingsGroup {
        title: Language.tr("Tema del escritorio", "Desktop theme")
        detail: Language.tr("Cambia la barra, el dock, los menús y los paneles a la vez", "Changes the bar, dock, menus and panels together")
        Item {
            width: parent.width
            height: cards.height + 32
            Flow {
                id: cards
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 16
                Repeater {
                    model: page.styles
                    DesktopStyleCard {
                        required property var modelData
                        objectName: "desktop-style-" + modelData.id
                        width: cards.width >= 420 ? (cards.width - 16) / 2 : cards.width
                        styleId: modelData.id
                        title: modelData.title
                        subtitle: modelData.subtitle
                        selected: AppearanceSettings.desktopStyle === modelData.id
                        enabled: AppearanceSettings.ready && !Theme.busy
                        onClicked: AppearanceSettings.setDesktopStyle(modelData.id)
                    }
                }
            }
        }
    }
    SettingsGroup {
        visible: AppearanceSettings.desktopStyle === "kali"
        title: Language.tr("Colores de Kali", "Kali colours")
        SettingsRow {
            title: Language.tr("Paleta", "Palette")
            detail: Language.tr("Claro u oscuro se elige en Colores", "Choose light or dark in Colours")
            SettingsCombo {
                objectName: "desktop-palette-mode"
                enabled: AppearanceSettings.ready && !Theme.busy
                options: [{value: "original", label: Language.tr("Originales de Kali", "Kali originals")}, {value: "shared", label: Language.tr("Paleta compartida", "Shared palette")}]
                value: AppearanceSettings.desktopPaletteMode
                onPicked: v => AppearanceSettings.setDesktopPaletteMode(v)
            }
        }
    }
    Text {
        visible: Theme.error.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        text: Theme.error
        color: Theme.red
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
}
