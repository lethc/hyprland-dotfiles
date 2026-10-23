pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PopupWindow {
    id: popup

    required property var barWindow
    property real positionX: 0

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 6
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: Math.min(content.implicitHeight + 28, Math.max(160, barWindow.screen.height - barWindow.height - 24))
    implicitWidth: 314
    visible: false

    GlassSurface {
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        radius: 12

        Flickable {
            id: viewport

            anchors.fill: parent
            anchors.margins: 14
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
                    radius: 2
                }
            }

            Column {
                id: content

                spacing: 8
                width: viewport.width

                Text {
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: "Google Sans Flex"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    text: "Tema · " + Theme.displayName
                    width: parent.width
                }
                ThemeSection {
                    mode: "light"
                    title: "Claros"
                    width: parent.width
                }
                Rectangle {
                    color: Appearance.divider
                    height: 1
                    width: parent.width
                }
                ThemeSection {
                    mode: "dark"
                    title: "Oscuros"
                    width: parent.width
                }
                Text {
                    color: Theme.muted
                    font.family: "Google Sans Flex"
                    font.pixelSize: 11
                    text: "Nombre: aplicar ahora · Casilla: usar en el horario."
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
                    radius: 5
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
                            font.family: "Google Sans Flex"
                            font.pixelSize: 12
                            text: "Horario automático"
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
                    font.family: "Google Sans Flex"
                    font.pixelSize: 11
                    text: Theme.busy ? "Guardando cambios…" : Theme.automatic ? "El horario usa los temas marcados de día y de noche." : "Los temas marcados se usarán al activar el horario automático."
                    width: parent.width
                    wrapMode: Text.Wrap
                }
                Text {
                    color: Theme.red
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                    text: Theme.error
                    visible: text.length > 0
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    component ThemeSection: Column {
        id: section

        readonly property string defaultId: mode === "light" ? Theme.dayTheme : Theme.nightTheme
        required property string mode
        readonly property var profiles: Theme.available.filter(profile => profile.mode === mode)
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
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                    text: section.title
                }
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 10
                text: "Predeterminado"
            }
        }
        Text {
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 11
            text: section.mode === "light" ? "Día · " + Theme.dayStart + "–" + Theme.nightStart : "Noche · " + Theme.nightStart + "–" + Theme.dayStart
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
                radius: 5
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
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                        text: option.modelData.name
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
                    text: "Usar " + option.modelData.name + " como tema " + (section.mode === "light" ? "claro" : "oscuro") + " del horario"

                    contentItem: Item {
                    }
                    indicator: Rectangle {
                        border.color: defaultChoice.checked ? Theme.accent : option.selected ? Theme.text : Theme.muted
                        border.width: 1
                        color: defaultChoice.checked ? Theme.accent : "transparent"
                        height: 14
                        radius: 4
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
                        text: option.scheduledDefault ? "Predeterminado del horario" : "Elegir para " + (section.mode === "light" ? "el día" : "la noche")
                        visible: defaultChoice.hovered

                        background: Rectangle {
                            border.color: Appearance.hairline
                            color: Appearance.panel
                            radius: 7
                        }
                        contentItem: Text {
                            color: Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 12
                            text: choiceTip.text
                        }
                    }
                }
            }
        }
        Text {
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 12
            text: "No hay temas en este grupo."
            visible: section.profiles.length === 0
            width: parent.width
        }
    }
}
