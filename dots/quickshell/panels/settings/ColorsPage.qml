pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The palettes shown as thumbnails, plus the day/night schedule.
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
    // The palette that follows the wallpaper, with its alternatives and the light/dark mode.
    SettingsGroup {
        objectName: "adaptive-colors"
        title: Language.tr("Adaptativo · fondo de pantalla", "Adaptive · wallpaper")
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
        // Other palettes from the same wallpaper: the first is the automatic
        // choice, the rest start from other colours of the image.
        Item {
            objectName: "adaptive-variants"
            visible: Theme.adaptiveVariants.length > 1
            width: parent.width
            height: variantFlow.height + 32
            Flow {
                id: variantFlow
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 12
                Repeater {
                    model: Theme.adaptiveVariants
                    Rectangle {
                        id: variant
                        required property var modelData
                        required property int index
                        readonly property bool chosen: Theme.adaptiveVariant === index
                        objectName: "adaptive-variant-" + index
                        width: 96
                        height: 64
                        radius: DesktopStyle.i3 ? 0 : 10
                        color: "transparent"
                        border.width: chosen ? 2 : variantMouse.containsMouse ? 1 : 0
                        border.color: chosen ? Theme.accent : Appearance.hairline
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: chosen
                        Accessible.name: index === 0 ? Language.tr("Automático", "Automatic") : Language.tr("Alternativa ", "Alternative ") + index
                        PaletteSwatch {
                            anchors.centerIn: parent
                            width: parent.width - 10
                            height: parent.height - 10
                            preview: variant.modelData
                        }
                        Rectangle {
                            // The automatic choice is marked with a small "A".
                            visible: variant.index === 0
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 3
                            width: 16
                            height: 16
                            radius: DesktopStyle.i3 ? 0 : 8
                            color: variant.modelData.accent
                            Text {
                                anchors.centerIn: parent
                                text: "A"
                                color: variant.modelData.background
                                font.family: Appearance.uiFont
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: variantMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: !Theme.busy && !variant.chosen
                            hoverEnabled: true
                            onClicked: Theme.setAdaptiveVariant(variant.index)
                        }
                    }
                }
            }
        }
        SettingsRow {
            title: Language.tr("Modo oscuro", "Dark mode")
            detail: (Theme.adaptive ? Language.tr("Cambia los colores del fondo entre claro y oscuro.", "Switches the wallpaper colours between light and dark.")
                    : Language.tr("Usa la paleta marcada como predeterminada de día o de noche.", "Uses the palette marked as the day or night default."))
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
    }
    PaletteGrid {
        title: Language.tr("Claros", "Light")
        profiles: page.light
    }
    PaletteGrid {
        title: Language.tr("Oscuros", "Dark")
        profiles: page.dark
    }
    SettingsGroup {
        title: Language.tr("Cambio automático", "Automatic switching")
        SettingsRow {
            title: Language.tr("Cambiar entre día y noche", "Switch between day and night")
            detail: Language.tr("Día desde las ", "Day from ") + Theme.dayStart + Language.tr(" · noche desde las ", " · night from ") + (Theme.nightStart || "19:00")
            DesktopSwitch {
                objectName: "palette-automatic"
                anchors.verticalCenter: parent.verticalCenter
                enabled: !Theme.busy
                checked: Theme.automatic
                onToggled: Theme.toggleAutomatic()
            }
        }
        SettingsRow {
            visible: Theme.automatic
            title: Language.tr("Paleta de día", "Day palette")
            SettingsCombo {
                enabled: !Theme.busy
                options: page.light.map(p => ({value: p.id, label: p.name || p.id}))
                value: Theme.dayTheme
                onPicked: v => Theme.setScheduledTheme("light", v)
            }
        }
        SettingsRow {
            visible: Theme.automatic
            title: Language.tr("Paleta de noche", "Night palette")
            SettingsCombo {
                enabled: !Theme.busy
                options: page.dark.map(p => ({value: p.id, label: p.name || p.id}))
                value: Theme.nightTheme
                onPicked: v => Theme.setScheduledTheme("dark", v)
            }
        }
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
