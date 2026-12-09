pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../core/DesktopStyles.js" as Styles

SettingsPage {
    id: page
    readonly property var styles: Styles.catalog(Language.english)
    readonly property string styleTitle: (styles.find(s => s.id === AppearanceSettings.desktopStyle) || {title: ""}).title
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
                // As many previews per row as fit, none wider than maxCard: a wide window
                // shows more of them instead of stretching each one.
                readonly property real minCard: 240
                readonly property real maxCard: 320
                readonly property int columns: Math.max(1, Math.min(page.styles.length, Math.floor((width + spacing) / (minCard + spacing))))
                Repeater {
                    model: page.styles
                    DesktopStyleCard {
                        required property var modelData
                        objectName: "desktop-style-" + modelData.id
                        width: Math.min(cards.maxCard, (cards.width - cards.spacing * (cards.columns - 1)) / cards.columns)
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
        objectName: "desktop-icons"
        title: Language.tr("Iconos de ", "Icons for ") + page.styleTitle
        detail: Language.tr("Cada estilo recuerda sus propios iconos", "Each style remembers its own icons")
        SettingsRow {
            title: Language.tr("Set de iconos", "Icon set")
            detail: Language.tr("Solo aparecen los sets instalados", "Only installed sets are listed")
            SettingsCombo {
                objectName: "desktop-icon-set"
                enabled: AppearanceSettings.ready && !Theme.busy && Theme.iconFamilies.length > 0
                options: Theme.iconFamilies.map(f => ({value: f.id, label: f.label + (f.id === Theme.iconDefault ? Language.tr(" · predeterminado", " · default") : "")}))
                value: Theme.iconFamily
                onPicked: v => AppearanceSettings.setDesktopIcons(v)
            }
        }
        SettingsRow {
            objectName: "desktop-adaptive-folders-row"
            visible: Theme.iconFamily === "nirvana"
            title: Language.tr("Carpetas con el color de acento", "Accent-coloured folders")
            detail: Language.tr("Las carpetas azules de Nirvana siguen el acento elegido en Colores", "Nirvana's blue folders follow the accent chosen in Colours")
            DesktopSwitch {
                objectName: "desktop-adaptive-folders"
                anchors.verticalCenter: parent.verticalCenter
                enabled: AppearanceSettings.ready && !Theme.busy
                checked: Theme.adaptiveFolders
                onToggled: AppearanceSettings.setAdaptiveFolders(checked)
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
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
}
