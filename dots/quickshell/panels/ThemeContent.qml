pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Flickable {
    implicitHeight: content.implicitHeight
    id: viewport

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
            text: Language.t("Tema · ") + Language.t(Theme.displayName)
            width: parent.width
        }
        // The palette that follows the wallpaper (theme-manager.py adaptive).
        Rectangle {
            objectName: "adaptive-theme"
            color: adaptiveMouse.containsMouse ? Appearance.hover : Theme.adaptive ? Appearance.selection : Appearance.control
            height: 34
            radius: DesktopStyle.i3 ? 0 : 5
            width: content.width

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                x: 6

                PaletteSwatch {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    paletteId: Theme.available.some(profile => profile.id === Theme.adaptiveId) ? Theme.adaptiveId : ""
                    visible: paletteId !== ""
                    width: 30
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.accent
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                    text: "wallpaper"
                    visible: !Theme.available.some(profile => profile.id === Theme.adaptiveId)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    text: Language.tr("Adaptativo · fondo de pantalla", "Adaptive · wallpaper")
                }
            }
            DesktopSwitch {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                checked: Theme.adaptive
                enabled: !Theme.busy

                onClicked: Theme.toggleAdaptive()
            }
            MouseArea {
                id: adaptiveMouse

                anchors.fill: parent
                anchors.rightMargin: 42
                cursorShape: Qt.PointingHandCursor
                enabled: !Theme.busy
                hoverEnabled: true

                onClicked: Theme.toggleAdaptive()
            }
        }
        // Other palettes from the same wallpaper, as on Android: the first is
        // the automatic choice, the rest start from other colours of the image.
        Column {
            objectName: "adaptive-variants"
            visible: Theme.adaptiveVariants.length > 1
            width: content.width
            spacing: 6

            Text {
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                text: Language.tr("Colores del fondo", "Wallpaper colours")
            }
            Row {
                spacing: 8

                Repeater {
                    model: Theme.adaptiveVariants

                    Rectangle {
                        id: variant
                        required property var modelData
                        required property int index
                        readonly property bool chosen: Theme.adaptiveVariant === index
                        width: 58
                        height: 44
                        radius: DesktopStyle.i3 ? 0 : 8
                        color: "transparent"
                        border.width: chosen ? 2 : variantMouse.containsMouse ? 1 : 0
                        border.color: chosen ? Theme.accent : Appearance.divider
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: chosen
                        Accessible.name: index === 0 ? Language.tr("Automático", "Automatic") : Language.tr("Alternativa ", "Alternative ") + index

                        PaletteSwatch {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            height: parent.height - 8
                            preview: variant.modelData
                        }
                        Rectangle {
                            // The automatic choice is marked with a small "A".
                            visible: variant.index === 0
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 1
                            width: 15; height: 15; radius: DesktopStyle.i3 ? 0 : 7.5
                            color: variant.modelData.accent
                            Text {
                                anchors.centerIn: parent
                                text: "A"
                                color: variant.modelData.background
                                font.family: Appearance.uiFont
                                font.pixelSize: 9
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
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Theme.adaptive ? (Theme.automatic ? Language.tr("Los colores siguen al fondo de pantalla; el horario elige claro u oscuro.", "The colours follow the wallpaper; the schedule picks light or dark.")
                    : (Theme.mode === "light" ? Language.tr("Los colores siguen al fondo de pantalla, en modo claro.", "The colours follow the wallpaper, in light mode.")
                        : Language.tr("Los colores siguen al fondo de pantalla, en modo oscuro.", "The colours follow the wallpaper, in dark mode.")))
                    + Language.tr(" Elegir otro tema lo desactiva.", " Choosing another theme turns it off.")
                : Language.tr("Toma los colores del fondo de pantalla y mantiene el modo claro u oscuro actual.", "Takes the colours from the wallpaper and keeps the current light or dark mode.")
            width: parent.width
            wrapMode: Text.Wrap
        }
        // Light or dark at once, with or without the wallpaper colours.
        Rectangle {
            objectName: "colour-mode"
            color: modeMouse.containsMouse ? Appearance.hover : Appearance.control
            height: 28
            radius: DesktopStyle.i3 ? 0 : 5
            width: content.width

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                x: 6

                Text {
                    color: modeMouse.containsMouse ? Theme.selectionInk : Theme.accent
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                    text: Theme.mode === "dark" ? "dark_mode" : "light_mode"
                }
                Text {
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    text: Language.tr("Modo oscuro", "Dark mode")
                }
            }
            DesktopSwitch {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                checked: Theme.mode === "dark"
                enabled: !Theme.busy

                onClicked: Theme.setMode(Theme.mode === "dark" ? "light" : "dark")
            }
            MouseArea {
                id: modeMouse

                anchors.fill: parent
                anchors.rightMargin: 42
                cursorShape: Qt.PointingHandCursor
                enabled: !Theme.busy
                hoverEnabled: true

                onClicked: Theme.setMode(Theme.mode === "dark" ? "light" : "dark")
            }
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: (Theme.adaptive ? Language.tr("Cambia los colores del fondo entre claro y oscuro.", "Switches the wallpaper colours between light and dark.")
                    : Language.tr("Usa el tema marcado como predeterminado de día o de noche.", "Uses the theme marked as the day or night default."))
                + (Theme.automatic ? Language.tr(" Desactiva el horario automático.", " Turns off the automatic schedule.") : "")
            width: parent.width
            wrapMode: Text.Wrap
        }
        Rectangle {
            color: Appearance.divider
            height: 1
            width: parent.width
        }
        ThemeSection {
            mode: "light"
            title: Language.t("Claros")
            width: parent.width
        }
        Rectangle {
            color: Appearance.divider
            height: 1
            width: parent.width
        }
        ThemeSection {
            mode: "dark"
            title: Language.t("Oscuros")
            width: parent.width
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Language.t("Nombre: aplicar ahora · Casilla: usar en el horario.")
            width: parent.width
            wrapMode: Text.Wrap
        }
        Rectangle {
            color: Appearance.divider
            height: 1
            width: parent.width
        }
        Rectangle {
            color: autoMouse.containsMouse ? Appearance.hover : Appearance.control
            height: 28
            radius: DesktopStyle.i3 ? 0 : 5
            width: content.width

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                x: 6

                Text {
                    color: autoMouse.containsMouse ? Theme.selectionInk : Theme.accent
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 20
                    text: Theme.automatic ? "schedule" : "schedule_send"
                }
                Text {
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    text: Language.t("Horario automático")
                }
            }
            DesktopSwitch {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                checked: Theme.automatic
                enabled: !Theme.busy

                onClicked: Theme.toggleAutomatic()
            }
            MouseArea {
                id: autoMouse

                anchors.fill: parent
                anchors.rightMargin: 42
                cursorShape: Qt.PointingHandCursor
                enabled: !Theme.busy
                hoverEnabled: true

                onClicked: Theme.toggleAutomatic()
            }
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Theme.busy ? Language.t("Guardando cambios…")
                : Theme.adaptive ? (Theme.automatic ? Language.tr("Con los colores del fondo: claro de día y oscuro de noche.", "With the wallpaper colours: light by day, dark at night.")
                    : Language.tr("Al activarlo, los colores del fondo cambiarán a claro de día y a oscuro de noche.", "When on, the wallpaper colours turn light by day and dark at night."))
                : Theme.automatic ? Language.t("El horario usa los temas marcados de día y de noche.") : Language.t("Los temas marcados se usarán al activar el horario automático.")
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
    }
    component ThemeSection: Column {
        id: section

        readonly property string defaultId: mode === "light" ? Theme.dayTheme : Theme.nightTheme
        required property string mode
        readonly property var profiles: Theme.palettes.filter(profile => profile.mode === mode)
        required property string title

        spacing: 2

        Item {
            height: 22
            width: parent.width

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7

                Text {
                    color: Theme.accent
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 14
                    text: section.mode === "light" ? "light_mode" : "dark_mode"
                }
                Text {
                    color: Theme.text
                    font.bold: true
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    text: section.title
                }
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
                text: Language.t("Predeterminado")
            }
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: section.mode === "light" ? Language.t("Día · ") + Theme.dayStart + "–" + Theme.nightStart : Language.t("Noche · ") + Theme.nightStart + "–" + Theme.dayStart
            width: parent.width
        }
        Repeater {
            model: section.profiles

            Rectangle {
                id: option

                required property var modelData
                readonly property bool scheduledDefault: modelData.id === section.defaultId
                readonly property bool selected: modelData.id === Theme.themeId

                color: selected ? Appearance.selection : mouse.containsMouse ? Appearance.hover : "transparent"
                height: 28
                opacity: Theme.busy ? 0.6 : 1
                radius: DesktopStyle.i3 ? 0 : 5
                width: section.width

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7
                    width: parent.width - 62
                    x: 6

                    Text {
                        color: Theme.text
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: option.selected ? "check" : ""
                        width: 20
                    }
                    Text {
                        color: Theme.text
                        elide: Text.ElideRight
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: Language.t(option.modelData.name)
                        width: parent.width - 27
                    }
                }
                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    anchors.rightMargin: 36
                    cursorShape: Qt.PointingHandCursor
                    enabled: !Theme.busy
                    hoverEnabled: true

                    onClicked: Theme.setTheme(option.modelData.id)
                }
                CheckBox {
                    id: defaultChoice

                    Accessible.name: text
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: option.scheduledDefault
                    enabled: !Theme.busy
                    implicitHeight: 28
                    implicitWidth: 36
                    objectName: "scheduled-theme-" + option.modelData.id
                    padding: 0
                    text: Language.t("Usar ") + option.modelData.name + Language.t(" como tema ") + (section.mode === "light" ? Language.t("claro") : Language.t("oscuro")) + Language.t(" del horario")

                    contentItem: Item {
                    }
                    indicator: Rectangle {
                        border.color: defaultChoice.checked ? Theme.accent : option.selected ? Theme.text : Theme.muted
                        border.width: 1
                        color: defaultChoice.checked ? Theme.accent : "transparent"
                        height: 14
                        radius: DesktopStyle.i3 ? 0 : 4
                        width: 14
                        x: 12
                        y: (defaultChoice.height - height) / 2

                        Text {
                            anchors.centerIn: parent
                            color: Theme.onAccent
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 12
                            text: "check"
                            visible: defaultChoice.checked
                        }
                    }

                    // Only persisted choices change the marker, including on errors.
                    onClicked: {
                        checked = Qt.binding(() => option.scheduledDefault);
                        Theme.setScheduledTheme(section.mode, option.modelData.id);
                    }

                    ToolTip {
                        id: choiceTip

                        delay: 450
                        parent: defaultChoice
                        text: option.scheduledDefault ? Language.t("Predeterminado del horario") : Language.t("Elegir para ") + (section.mode === "light" ? Language.t("el día") : Language.t("la noche"))
                        visible: defaultChoice.hovered

                        background: Rectangle {
                            border.color: Appearance.hairline
                            color: Appearance.panel
                            radius: DesktopStyle.i3 ? 0 : 7
                        }
                        contentItem: Text {
                            color: Theme.text
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: choiceTip.text
                        }
                    }
                }
            }
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: Language.t("No hay temas en este grupo.")
            visible: section.profiles.length === 0
            width: parent.width
        }
    }
}
