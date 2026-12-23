pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// Overview of the top bar: what a fresh installation uses, which elements
// now use another option, and editors to change or restore each one.
// `groups` comes from BarDefaultsReport.report(); edits are only requested
// here and applied by DesktopSettings.applyBarEdit().
Item {
    id: page

    signal editRequested(var edit, var value)
    signal linkRequested(string path)

    property var groups: []
    // Cards at the end for what has a page of its own: [{path, icon, title, detail}].
    property var links: []
    property bool changedOnly: false
    // The row of the report that holds the theme of the bar, for its cards.
    readonly property var themeRow: groups.reduce((found, group) => found || group.rows.find(row => row.id === "barTheme") || null, null)
    readonly property int changedCount: groups.reduce((total, group) => total + group.rows.filter(row => row.changed).length, 0)
    readonly property var visibleGroups: groups.map(group => Object.assign({}, group, {
            // The theme has its cards, which leave with the rest while only the changes show.
            rows: group.rows.filter(row => page.changedOnly ? row.changed : row.id !== "barTheme")
        })).filter(group => group.rows.length > 0)

    Rectangle {
        id: summary
        objectName: "bar-defaults-summary"
        width: parent.width
        height: 66
        radius: DesktopStyle.i3 ? 0 : 12
        color: Theme.alpha(Theme.surface, Appearance.light ? .85 : .70)
        Text {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            text: page.changedCount ? "tune" : "check_circle"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 24
            color: Theme.accent
        }
        Column {
            x: 54
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 150
            spacing: 4
            Text {
                objectName: "bar-defaults-count"
                width: parent.width
                elide: Text.ElideRight
                text: page.changedCount === 0 ? Language.tr("Todo usa los valores por defecto", "Everything uses the defaults")
                    : page.changedCount === 1 ? Language.tr("1 opción distinta de la predeterminada", "1 option differs from the default")
                    : Language.tr(page.changedCount + " opciones distintas de las predeterminadas", page.changedCount + " options differ from the defaults")
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 13
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Language.tr("Valores de una instalación nueva", "Values of a fresh installation")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
        }
        Text {
            anchors.right: changedSwitch.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Solo cambios", "Changes only")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        DesktopSwitch {
            id: changedSwitch
            objectName: "bar-defaults-changed-only"
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            checked: page.changedOnly
            onToggled: page.changedOnly = checked
            Accessible.name: Language.tr("Mostrar solo los cambios", "Show changes only")
        }
    }

    ScrollView {
        id: scroll
        objectName: "bar-defaults-scroll"
        y: summary.height + 12
        width: parent.width
        height: parent.height - y
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        Column {
            width: scroll.availableWidth
            spacing: 12

            Rectangle {
                objectName: "bar-themes"
                visible: !!page.themeRow && !page.changedOnly
                width: parent.width
                height: themes.implicitHeight + 28
                radius: DesktopStyle.i3 ? 0 : 12
                color: Theme.alpha(Theme.surface, Appearance.light ? .85 : .70)

                Column {
                    id: themes
                    x: 16
                    y: 14
                    width: parent.width - 32
                    spacing: 10
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Language.tr("Tema de la barra", "Bar theme") + (DesktopStyle.skyline ? "" : Language.tr(" · solo en el estilo Skyline", " · only in the Skyline style"))
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Row {
                        id: cards
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: [
                                {id: "glass", title: Language.tr("Clásica", "Classic"), subtitle: Language.tr("Una pieza por elemento", "A piece for each item")},
                                {id: "islands", title: Language.tr("Islas", "Islands"), subtitle: Language.tr("Grupos con sus números", "Groups with their numbers")},
                                {id: "mix", title: Language.tr("Mezcla", "Mix"), subtitle: Language.tr("Grupos con columnas", "Groups with columns")}
                            ]
                            BarThemeCard {
                                required property var modelData
                                objectName: "bar-theme-" + modelData.id
                                width: (cards.width - 2 * cards.spacing) / 3
                                themeId: modelData.id
                                title: modelData.title
                                subtitle: modelData.subtitle
                                selected: page.themeRow?.edit.value === modelData.id
                                enabled: DesktopStyle.skyline
                                onClicked: page.editRequested(page.themeRow.edit, modelData.id)
                            }
                        }
                    }
                }
            }

            Repeater {
                model: page.visibleGroups

                Rectangle {
                    id: card
                    required property var modelData
                    objectName: "bar-defaults-group-" + modelData.id
                    width: parent.width
                    height: rows.implicitHeight + 24
                    radius: DesktopStyle.i3 ? 0 : 12
                    color: Theme.alpha(Theme.surface, Appearance.light ? .85 : .70)

                    Column {
                        id: rows
                        x: 16
                        y: 12
                        width: parent.width - 32
                        spacing: 0
                        Item {
                            width: rows.width
                            height: 26
                            ConfirmButton {
                                objectName: "bar-defaults-reset-" + card.modelData.id
                                visible: !!card.modelData.reset
                                anchors.right: parent.right
                                flat: !armed
                                label: Language.t("Restablecer el orden")
                                onConfirmed: page.editRequested(card.modelData.reset, null)
                            }
                            Text {
                                width: parent.width * .32
                                elide: Text.ElideRight
                                text: card.modelData.title
                                color: Theme.text
                                font.family: Appearance.uiFont
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Text {
                                x: parent.width * .34
                                y: 2
                                text: Language.tr("Predeterminado", "Default")
                                color: Theme.muted
                                font.family: Appearance.uiFont
                                font.pixelSize: 10
                                font.capitalization: Font.AllUppercase
                            }
                        }
                        Repeater {
                            model: card.modelData.rows

                            Item {
                                id: line
                                required property var modelData
                                required property int index
                                readonly property var edit: modelData.edit
                                objectName: "bar-defaults-row-" + modelData.id
                                width: rows.width
                                height: line.modelData.changed ? 56 : 40

                                Rectangle {
                                    visible: line.index > 0
                                    width: parent.width
                                    height: 1
                                    color: Appearance.divider
                                }
                                Text {
                                    y: 12
                                    width: parent.width * .32
                                    elide: Text.ElideRight
                                    text: line.modelData.label
                                    color: Theme.text
                                    font.family: Appearance.uiFont
                                    font.pixelSize: 12
                                }
                                Text {
                                    x: parent.width * .34
                                    y: 12
                                    width: parent.width * .30
                                    elide: Text.ElideRight
                                    text: line.modelData.defaultValue
                                    color: Theme.muted
                                    font.family: Appearance.uiFont
                                    font.pixelSize: 12
                                    Accessible.name: Language.tr("Predeterminado: ", "Default: ") + line.modelData.defaultValue
                                }
                                Rectangle {
                                    objectName: "bar-defaults-current-" + line.modelData.id
                                    visible: line.modelData.changed
                                    x: parent.width * .34 - 6
                                    y: 31
                                    width: Math.min(parent.width * .30 + 6, current.implicitWidth + 12)
                                    height: 20
                                    radius: DesktopStyle.i3 ? 0 : 6
                                    color: Theme.alpha(Theme.accent, .16)
                                    Text {
                                        id: current
                                        x: 6
                                        width: parent.width - 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: Language.tr("Ahora: ", "Now: ") + line.modelData.currentValue
                                        color: Theme.accent
                                        font.family: Appearance.uiFont
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }
                                Row {
                                    anchors.right: parent.right
                                    y: 6
                                    height: 28
                                    spacing: 6

                                    ComboBox {
                                        id: picker
                                        objectName: "bar-defaults-choice-" + line.modelData.id
                                        visible: line.edit?.type === "choice"
                                        width: Math.min(176, line.width * .30)
                                        height: 28
                                        model: visible ? line.edit.options : []
                                        textRole: "label"
                                        valueRole: "value"
                                        currentIndex: visible ? line.edit.options.findIndex(option => option.value === line.edit.value) : -1
                                        font.family: Appearance.uiFont
                                        font.pixelSize: 12
                                        onActivated: index => page.editRequested(line.edit, line.edit.options[index].value)
                                        Accessible.name: line.modelData.label
                                        background: Rectangle {
                                            radius: DesktopStyle.i3 ? 0 : 8
                                            color: picker.down ? Appearance.pressed : picker.hovered ? Appearance.hover : Appearance.control
                                            border.width: picker.visualFocus ? 1 : 0
                                            border.color: Theme.accent
                                        }
                                        contentItem: Text {
                                            leftPadding: 10
                                            rightPadding: 24
                                            text: picker.displayText
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter
                                            color: Theme.text
                                            font: picker.font
                                        }
                                        indicator: Text {
                                            x: picker.width - width - 6
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "expand_more"
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 18
                                            color: Theme.muted
                                        }
                                        delegate: ItemDelegate {
                                            id: option
                                            required property var modelData
                                            required property int index
                                            width: ListView.view ? ListView.view.width : picker.width
                                            height: 30
                                            enabled: !option.modelData.blocked
                                            highlighted: picker.highlightedIndex === index
                                            contentItem: Text {
                                                text: option.modelData.label
                                                elide: Text.ElideRight
                                                verticalAlignment: Text.AlignVCenter
                                                opacity: option.enabled ? 1 : .45
                                                color: option.modelData.value === line.edit?.value ? Theme.accent : Theme.text
                                                font.family: Appearance.uiFont
                                                font.pixelSize: 12
                                                font.bold: option.modelData.value === line.edit?.value
                                            }
                                            background: Rectangle {
                                                radius: DesktopStyle.i3 ? 0 : 6
                                                color: option.highlighted ? Appearance.hover : "transparent"
                                            }
                                        }
                                        popup: Popup {
                                            y: picker.height + 4
                                            width: Math.max(picker.width, 200)
                                            implicitHeight: Math.min(contentItem.implicitHeight + 12, 280)
                                            padding: 6
                                            contentItem: ListView {
                                                clip: true
                                                implicitHeight: contentHeight
                                                model: picker.popup.visible ? picker.delegateModel : null
                                                currentIndex: picker.highlightedIndex
                                                ScrollIndicator.vertical: ScrollIndicator {}
                                            }
                                            background: Rectangle {
                                                radius: DesktopStyle.i3 ? 0 : 10
                                                color: Theme.surface
                                                border.width: 1
                                                border.color: Appearance.hairline
                                            }
                                        }
                                    }
                                    DesktopSwitch {
                                        objectName: "bar-defaults-toggle-" + line.modelData.id
                                        visible: line.edit?.type === "toggle"
                                        anchors.verticalCenter: parent.verticalCenter
                                        checked: visible && line.edit.value === true
                                        onToggled: page.editRequested(line.edit, checked)
                                        Accessible.name: line.modelData.label
                                    }
                                    ConfirmButton {
                                        objectName: "bar-defaults-restore-" + line.modelData.id
                                        // An order or the controls of a monitor cannot be picked again from a list.
                                        asks: line.edit?.type === "reset"
                                        // Keep the slot so editors line up whether or not a row changed.
                                        visible: !!line.edit
                                        enabled: line.modelData.changed
                                        opacity: enabled ? 1 : 0
                                        width: 28
                                        height: 28
                                        leftPadding: 0
                                        rightPadding: 0
                                        flat: !armed
                                        label: "restart_alt"
                                        question: "check"
                                        font.family: "Material Symbols Rounded"
                                        font.pixelSize: 18
                                        onConfirmed: page.editRequested(line.edit, line.edit.defaultRaw)
                                        Accessible.name: Language.tr("Restaurar valor predeterminado", "Restore default")
                                        ToolTip.visible: hovered
                                        ToolTip.delay: 500
                                        ToolTip.text: armed ? Language.tr("Pulsa otra vez para confirmar", "Click again to confirm") : Language.tr("Restaurar: ", "Restore: ") + line.modelData.defaultValue
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Repeater {
                model: page.changedOnly ? [] : page.links

                SettingsLink {
                    required property var modelData
                    objectName: "bar-link-" + modelData.path
                    symbol: modelData.icon
                    title: modelData.title
                    detail: modelData.detail
                    onClicked: page.linkRequested(modelData.path)
                }
            }
        }
    }
}
