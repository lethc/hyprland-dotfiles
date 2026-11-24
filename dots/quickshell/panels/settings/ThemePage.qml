pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../core/DesktopStyles.js" as Styles

SettingsPage {
    id: page
    readonly property var styles: Styles.catalog(Language.english)
    signal i3OptionsRequested()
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
                        // The i3 bar's own options float over its preview.
                        DesktopButton {
                            objectName: parent.styleId === "i3" ? "i3-options" : ""
                            z: 10
                            visible: parent.styleId === "i3"
                            x: parent.width - width - 10
                            y: 10
                            height: 30
                            primary: true
                            text: "⚙  " + Language.tr("Opciones de i3", "i3 options")
                            ToolTip.visible: hovered
                            ToolTip.text: Language.tr("Módulos de la barra y privacidad para directos", "Bar modules and privacy for streams")
                            onClicked: page.i3OptionsRequested()
                        }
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
