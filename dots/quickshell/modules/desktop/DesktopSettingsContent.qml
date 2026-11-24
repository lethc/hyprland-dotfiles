pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../services/DesktopLayout.js" as Layout

// "Desktop settings" body: arrangement, icon size and the desktop organiser.
Item {
    id: page

    required property var store
    signal closeRequested()
    signal moveRequested()

    implicitWidth: 452
    implicitHeight: column.y + column.implicitHeight + 16

    readonly property var categoryRows: [
        {id: "apps", text: Language.tr("Aplicaciones", "Apps")},
        {id: "documents", text: Language.tr("Documentos", "Documents")},
        {id: "pictures", text: Language.tr("Imágenes", "Pictures")},
        {id: "videos", text: Language.tr("Vídeos", "Videos")},
        {id: "music", text: Language.tr("Música", "Music")},
        {id: "folders", text: Language.tr("Carpetas", "Folders")},
        {id: "others", text: Language.tr("Otros", "Others")}
    ]

    component Card: Rectangle {
        width: column.width
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 10)
        color: Appearance.card
        border.width: DesktopStyle.kali ? 1 : 0
        border.color: Appearance.hairline
    }
    component Label: Text {
        font.family: Appearance.uiFont
        font.pixelSize: 13
        color: Theme.text
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    component SwitchRow: Card {
        id: switchRow
        property alias text: rowLabel.text
        property bool checked: false
        property string name: ""
        signal toggled(bool value)
        height: 46
        Label {
            id: rowLabel
            x: 16
            width: parent.width - 80
            anchors.verticalCenter: parent.verticalCenter
        }
        DesktopSwitch {
            objectName: "desktop-setting-" + switchRow.name
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            checked: switchRow.checked
            onToggled: switchRow.toggled(checked)
        }
    }

    MouseArea {
        // The header moves the window, like the main settings dialog.
        width: parent.width
        height: 52
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onPressed: page.moveRequested()
    }
    Text {
        y: 18
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: Language.tr("Ajustes del escritorio", "Desktop settings")
        font.family: Appearance.uiFont
        font.pixelSize: 14
        font.bold: true
        color: Theme.text
    }
    AbstractButton {
        id: close
        objectName: "desktop-settings-close"
        x: parent.width - width - 12
        y: 12
        width: 28
        height: 28
        Accessible.name: Language.tr("Cerrar", "Close")
        onClicked: page.closeRequested()
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 14
            color: close.down ? Appearance.pressed : close.hovered ? Appearance.hover : "transparent"
        }
        contentItem: Text {
            text: "close"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            color: Theme.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Column {
        id: column
        x: 16
        y: 52
        width: parent.width - 32
        spacing: 8

        SwitchRow {
            name: "auto-arrange"
            text: Language.tr("Organizar iconos automáticamente", "Auto arrange icons")
            checked: page.store.autoArrange
            onToggled: value => page.store.setAutoArrange(value)
        }

        Card {
            height: 92
            Label {
                x: 16
                y: 14
                text: Language.tr("Tamaño de los iconos", "Icon size")
            }
            Text {
                x: 14
                y: 46
                text: "draft"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 15
                color: Theme.muted
            }
            Slider {
                id: size
                objectName: "desktop-setting-icon-size"
                x: 36
                y: 36
                width: parent.width - 80
                height: 36
                from: 0
                to: Layout.ICON_SIZES.length - 1
                stepSize: 1
                snapMode: Slider.SnapAlways
                value: page.store.iconSizeIndex
                onMoved: page.store.setIconSize(value)
                background: Item {
                    x: size.leftPadding
                    y: size.topPadding + size.availableHeight / 2 - 2
                    width: size.availableWidth
                    height: 4
                    Rectangle {
                        width: parent.width
                        height: 4
                        radius: DesktopStyle.i3 ? 0 : 2
                        color: Appearance.pressed
                    }
                    Rectangle {
                        width: size.visualPosition * parent.width
                        height: 4
                        radius: DesktopStyle.i3 ? 0 : 2
                        color: Theme.accent
                    }
                    Repeater {
                        model: Layout.ICON_SIZES.length
                        Rectangle {
                            required property int index
                            x: index / (Layout.ICON_SIZES.length - 1) * (parent.width - 1)
                            y: 10
                            width: 1
                            height: 6
                            color: Theme.muted
                        }
                    }
                }
                handle: Rectangle {
                    x: size.leftPadding + size.visualPosition * (size.availableWidth - width)
                    y: size.topPadding + size.availableHeight / 2 - height / 2
                    width: 18
                    height: 18
                    radius: DesktopStyle.i3 ? 0 : 9
                    color: Theme.accent
                    border.width: 2
                    border.color: Qt.lighter(Theme.mode === "light" ? Theme.background : Theme.text, 1.08)
                }
            }
            Text {
                x: parent.width - 30
                y: 41
                text: "draft"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 24
                color: Theme.muted
            }
        }

        SwitchRow {
            name: "organizer"
            text: Language.tr("Activar el organizador del escritorio", "Enable desktop organiser")
            checked: page.store.organizer
            onToggled: value => page.store.setOrganizer(value)
        }

        Card {
            visible: page.store.organizer
            height: visible ? 40 + Math.ceil(page.categoryRows.length / 3) * 34 + 6 : 0
            Label {
                x: 16
                y: 12
                text: Language.tr("Organizar por", "Organise by")
            }
            Grid {
                x: 8
                y: 38
                width: parent.width - 16
                columns: 3
                Repeater {
                    model: page.categoryRows
                    CheckBox {
                        id: box
                        required property var modelData
                        objectName: "desktop-category-" + modelData.id
                        width: (parent.width) / 3
                        height: 34
                        checked: !!page.store.categories[modelData.id]
                        onToggled: page.store.setCategory(modelData.id, checked)
                        text: modelData.text
                        indicator: Rectangle {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 2 : 4)
                            color: box.checked ? Theme.accent : "transparent"
                            border.width: box.checked ? 0 : 1.5
                            border.color: Theme.muted
                            Text {
                                anchors.centerIn: parent
                                visible: box.checked
                                text: "check"
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.onAccent
                            }
                        }
                        contentItem: Text {
                            leftPadding: 32
                            verticalAlignment: Text.AlignVCenter
                            text: box.text
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 13
                            color: Theme.text
                        }
                    }
                }
            }
        }

        Card {
            visible: page.store.organizer
            height: visible ? 88 : 0
            Label {
                x: 16
                y: 14
                width: parent.width - 80
                text: Language.tr("Ocultar todas las colecciones con un clic", "Hide all collections with one click")
            }
            DesktopSwitch {
                objectName: "desktop-setting-hide-shortcut"
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 12
                checked: page.store.hideShortcut
                onToggled: page.store.setHideShortcut(checked)
            }
            Rectangle {
                x: 12
                y: 44
                width: parent.width - 24
                height: 1
                color: Appearance.divider
            }
            Label {
                x: 16
                y: 56
                width: parent.width - 110
                text: Language.tr("Atajo para ocultar/mostrar colecciones", "Hide/show collections shortcut")
                opacity: page.store.hideShortcut ? 1 : .5
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                y: 53
                spacing: 4
                opacity: page.store.hideShortcut ? 1 : .5
                Repeater {
                    model: ["Alt", "O"]
                    Rectangle {
                        required property string modelData
                        width: Math.max(26, key.implicitWidth + 14)
                        height: 22
                        radius: DesktopStyle.i3 ? 0 : 5
                        color: Theme.mode === "light" ? "white" : Appearance.control
                        border.width: 1
                        border.color: Appearance.hairline
                        Text {
                            id: key
                            anchors.centerIn: parent
                            text: parent.modelData
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            color: Theme.text
                        }
                    }
                }
            }
        }

        Card {
            visible: page.store.monitorNames.length > 1
            height: visible ? 46 : 0
            Label {
                x: 16
                width: parent.width / 2 - 20
                anchors.verticalCenter: parent.verticalCenter
                text: Language.tr("Iconos en la pantalla", "Icons on display")
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: page.store.monitorNames
                    AbstractButton {
                        id: chip
                        required property string modelData
                        readonly property bool chosen: page.store.iconScreen === modelData
                        width: chipText.implicitWidth + 18
                        height: 26
                        onClicked: page.store.setMonitor(modelData)
                        background: Rectangle {
                            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 13)
                            color: chip.chosen ? Theme.accent : chip.hovered ? Appearance.hover : Appearance.control
                        }
                        contentItem: Text {
                            id: chipText
                            text: chip.modelData
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            color: chip.chosen ? Theme.onAccent : Theme.text
                        }
                    }
                }
            }
        }

        Text {
            visible: !!page.store.error
            width: parent.width
            wrapMode: Text.Wrap
            text: page.store.error
            font.family: Appearance.uiFont
            font.pixelSize: 11
            color: Theme.red
        }
    }
}
