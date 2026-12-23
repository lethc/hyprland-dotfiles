pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// Everything about the colours: the wallpaper, light and dark with their schedule, and the
// palettes as thumbnails. ThemeContent.qml is the short version, in the bar and quick settings.
SettingsPage {
    id: page
    readonly property var light: Theme.palettes.filter(p => p.mode === "light")
    readonly property var dark: Theme.palettes.filter(p => p.mode === "dark")
    component PaletteGrid: SettingsGroup {
        id: grid
        property var profiles: []
        Item {
            width: parent.width
            height: flow.height + 32
            Flow {
                id: flow
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 16
                Repeater {
                    model: grid.profiles
                    PaletteCard {
                        required property var modelData
                        objectName: "palette-" + modelData.id
                        profile: modelData
                        width: Math.max(130, (flow.width - 16 * 3) / 4)
                        selected: Theme.themeId === modelData.id
                        enabled: !Theme.busy
                        onClicked: Theme.setTheme(modelData.id)
                    }
                }
            }
        }
    }
    // The palette that follows the wallpaper, with its alternatives.
    SettingsGroup {
        objectName: "adaptive-colors"
        title: Language.tr("Fondo de pantalla", "Wallpaper")
        SettingsRow {
            title: Language.tr("Seguir el fondo de pantalla", "Follow the wallpaper")
            detail: Theme.adaptive
                ? (Theme.automatic ? Language.tr("Los colores siguen al fondo de pantalla; el horario elige claro u oscuro.", "The colours follow the wallpaper; the schedule picks light or dark.")
                    : (Theme.mode === "light" ? Language.tr("Los colores siguen al fondo de pantalla, en modo claro.", "The colours follow the wallpaper, in light mode.")
                        : Language.tr("Los colores siguen al fondo de pantalla, en modo oscuro.", "The colours follow the wallpaper, in dark mode.")))
                    + Language.tr(" Elegir otra paleta lo desactiva.", " Choosing another palette turns it off.")
                : Language.tr("Toma los colores del fondo de pantalla y mantiene el modo claro u oscuro actual.", "Takes the colours from the wallpaper and keeps the current light or dark mode.")
            DesktopSwitch {
                id: followSwitch
                objectName: "adaptive-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: !Theme.busy
                checked: Theme.adaptive
                onToggled: {
                    Theme.toggleAdaptive();
                    // Only the persisted state is shown, also when the change fails.
                    checked = Qt.binding(() => Theme.adaptive);
                }
            }
        }
        Item {
            objectName: "adaptive-variants"
            visible: Theme.adaptiveVariants.length > 1
            width: parent.width
            height: variantFlow.height + 32
            AdaptiveVariants {
                id: variantFlow
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 12
                thumbWidth: 96
                thumbHeight: 64
            }
        }
    }
    // What light and dark mean, by hand or by the hour.
    SettingsGroup {
        objectName: "light-and-dark"
        title: Language.tr("Claro y oscuro", "Light and dark")
        SettingsRow {
            title: Language.tr("Modo oscuro", "Dark mode")
            detail: (Theme.adaptive ? Language.tr("Cambia los colores del fondo entre claro y oscuro.", "Switches the wallpaper colours between light and dark.")
                    : Language.tr("Cambia entre la paleta del modo claro y la del oscuro.", "Switches between the light mode palette and the dark mode one."))
                + (Theme.automatic ? Language.tr(" Desactiva el horario automático.", " Turns off the automatic schedule.") : "")
            DesktopSwitch {
                id: darkSwitch
                objectName: "colour-mode-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: !Theme.busy
                checked: Theme.mode === "dark"
                onToggled: {
                    Theme.setMode(Theme.mode === "dark" ? "light" : "dark");
                    checked = Qt.binding(() => Theme.mode === "dark");
                }
            }
        }
        SettingsRow {
            title: Language.tr("Horario automático", "Automatic schedule")
            detail: Language.tr("Claro desde las ", "Light from ") + Theme.dayStart + Language.tr(" · oscuro desde las ", " · dark from ") + (Theme.nightStart || "19:00")
            DesktopSwitch {
                objectName: "palette-automatic"
                anchors.verticalCenter: parent.verticalCenter
                enabled: !Theme.busy
                checked: Theme.automatic
                onToggled: {
                    Theme.toggleAutomatic();
                    checked = Qt.binding(() => Theme.automatic);
                }
            }
        }
        // While the colours come from the wallpaper there is nothing to choose for each mode.
        SettingsRow {
            objectName: "light-palette-row"
            visible: !Theme.adaptive
            title: Language.tr("Paleta del modo claro", "Light mode palette")
            detail: Language.tr("La usan el modo claro y el horario", "Used by light mode and the schedule")
            SettingsCombo {
                objectName: "light-palette"
                enabled: !Theme.busy
                options: page.light.map(p => ({value: p.id, label: p.name || p.id}))
                value: Theme.dayTheme
                onPicked: v => Theme.setScheduledTheme("light", v)
            }
        }
        SettingsRow {
            objectName: "dark-palette-row"
            visible: !Theme.adaptive
            title: Language.tr("Paleta del modo oscuro", "Dark mode palette")
            detail: Language.tr("La usan el modo oscuro y el horario", "Used by dark mode and the schedule")
            SettingsCombo {
                objectName: "dark-palette"
                enabled: !Theme.busy
                options: page.dark.map(p => ({value: p.id, label: p.name || p.id}))
                value: Theme.nightTheme
                onPicked: v => Theme.setScheduledTheme("dark", v)
            }
        }
    }
    PaletteGrid {
        title: Language.tr("Paletas claras", "Light palettes")
        profiles: page.light
    }
    PaletteGrid {
        title: Language.tr("Paletas oscuras", "Dark palettes")
        profiles: page.dark
    }
    Text {
        objectName: "palette-folders-note"
        visible: Theme.iconFamily === "nirvana" && Theme.adaptiveFolders
        width: parent.width
        wrapMode: Text.WordWrap
        text: Language.tr("Las carpetas de Nirvana siguen el acento de la paleta; se puede cambiar en Tema del escritorio.", "Nirvana's folders follow the palette accent; change this in Desktop theme.")
        color: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 11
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
