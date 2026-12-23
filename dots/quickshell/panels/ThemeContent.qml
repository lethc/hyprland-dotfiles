pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// The colours at hand, from the bar and from quick settings: follow the wallpaper, light or
// dark, and the palettes of the mode in use. The schedule, the palette of each mode and the
// explanations are in Settings → Colours (panels/settings/ColorsPage.qml).
Flickable {
    id: viewport

    signal settingsRequested

    implicitHeight: content.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    contentHeight: content.implicitHeight
    contentWidth: width

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
        width: 4

        contentItem: Rectangle {
            color: Appearance.divider
            implicitWidth: 4
            radius: DesktopStyle.i3 ? 0 : 2
        }
    }

    Column {
        id: content

        spacing: 8
        width: viewport.width

        Text {
            color: Theme.text
            elide: Text.ElideRight
            font.family: Appearance.uiFont
            font.pixelSize: 14
            font.weight: Font.DemiBold
            text: Language.t("Colores · ") + Language.t(Theme.displayName)
            width: parent.width
        }
        // The palette that follows the wallpaper (theme-manager.py adaptive).
        SwitchRow {
            objectName: "adaptive-theme"
            symbol: "wallpaper"
            label: Language.tr("Seguir el fondo de pantalla", "Follow the wallpaper")
            on: Theme.adaptive
            onFlipped: Theme.toggleAdaptive()
        }
        AdaptiveVariants {
            objectName: "adaptive-variants"
            visible: Theme.adaptiveVariants.length > 1
            width: parent.width
        }
        // Light or dark at once, with or without the wallpaper colours.
        SwitchRow {
            objectName: "colour-mode"
            symbol: Theme.mode === "dark" ? "dark_mode" : "light_mode"
            label: Language.tr("Modo oscuro", "Dark mode")
            on: Theme.mode === "dark"
            onFlipped: Theme.setMode(Theme.mode === "dark" ? "light" : "dark")
        }
        // A card applies its palette now.
        Flow {
            id: grid

            readonly property real cardWidth: Math.floor((width - (columns - 1) * spacing) / columns)
            readonly property int columns: Math.max(2, Math.floor((width + spacing) / (88 + spacing)))

            objectName: "palette-cards"
            spacing: 8
            topPadding: 4
            width: parent.width

            Repeater {
                model: Theme.palettes.filter(profile => profile.mode === Theme.mode)

                Rectangle {
                    id: card

                    required property var modelData
                    readonly property bool selected: modelData.id === Theme.themeId

                    Accessible.name: Language.t(modelData.name)
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    border.color: selected ? Theme.accent : Appearance.divider
                    border.width: selected ? 2 : cardMouse.containsMouse ? 1 : 0
                    color: selected ? Appearance.selection : cardMouse.containsMouse ? Appearance.hover : "transparent"
                    height: 84
                    objectName: "theme-card-" + modelData.id
                    opacity: Theme.busy ? 0.6 : 1
                    radius: DesktopStyle.i3 ? 0 : 8
                    width: grid.cardWidth

                    PaletteSwatch {
                        height: 44
                        paletteId: card.modelData.id
                        width: parent.width - 10
                        x: 5
                        y: 5
                    }
                    // "Family · variant": the family, then the variant under it.
                    Column {
                        readonly property var parts: Language.t(card.modelData.name).split(" · ")

                        width: parent.width - 10
                        x: 5
                        y: 54

                        Text {
                            color: Theme.text
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                            font.weight: card.selected ? Font.DemiBold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            text: parent.parts[0]
                            width: parent.width
                        }
                        Text {
                            color: Theme.muted
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            text: parent.parts.slice(1).join(" · ")
                            visible: text.length > 0
                            width: parent.width
                        }
                    }
                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !Theme.busy
                        hoverEnabled: true

                        onClicked: Theme.setTheme(card.modelData.id)
                    }
                }
            }
        }
        // Said only while it matters: these choices stop the schedule.
        Text {
            objectName: "colours-schedule-note"
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Language.tr("El horario automático está activo; cambiar el modo o la paleta lo desactiva.", "The automatic schedule is on; changing the mode or the palette turns it off.")
            visible: Theme.automatic
            width: parent.width
            wrapMode: Text.Wrap
        }
        Text {
            color: Theme.red
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: Theme.error
            visible: text.length > 0
            width: parent.width
            wrapMode: Text.Wrap
        }
        DesktopButton {
            objectName: "colours-settings"
            flat: true
            text: Language.tr("Horario y más opciones…", "Schedule and more options…")
            onClicked: viewport.settingsRequested()
        }
    }
}
