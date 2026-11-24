pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// The palettes shown as thumbnails, plus the day/night schedule.
SettingsPage {
    id: page
    readonly property var light: Theme.available.filter(p => p.mode === "light")
    readonly property var dark: Theme.available.filter(p => p.mode === "dark")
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
                        enabled: !Theme.busy && !Theme.paletteLocked
                        opacity: enabled || selected ? 1 : .4
                        onClicked: Theme.setTheme(modelData.id)
                    }
                }
            }
        }
    }
    Text {
        visible: Theme.paletteLocked
        width: parent.width
        wrapMode: Text.WordWrap
        text: Theme.lockedNote
        color: Theme.accent
        font.family: "Google Sans Flex"
        font.pixelSize: 12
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
        enabled: !Theme.paletteLocked
        opacity: enabled ? 1 : .4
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
        visible: Theme.error.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        text: Theme.error
        color: Theme.red
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
}
