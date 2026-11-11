pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// Read-only overview of the top bar: what a fresh installation uses, and
// which elements now use another option. `groups` comes from
// BarDefaultsReport.report().
Item {
    id: page

    property var groups: []
    property bool changedOnly: false
    readonly property int changedCount: groups.reduce((total, group) => total + group.rows.filter(row => row.changed).length, 0)
    readonly property var visibleGroups: groups.map(group => Object.assign({}, group, {
            rows: group.rows.filter(row => !page.changedOnly || row.changed)
        })).filter(group => group.rows.length > 0)

    Rectangle {
        id: summary
        objectName: "bar-defaults-summary"
        width: parent.width
        height: 66
        radius: 12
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
                font.family: "Google Sans Flex"
                font.pixelSize: 13
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Language.tr("Valores de una instalación nueva", "Values of a fresh installation")
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 11
            }
        }
        Text {
            anchors.right: changedSwitch.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Solo cambios", "Changes only")
            color: Theme.muted
            font.family: "Google Sans Flex"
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

            Repeater {
                model: page.visibleGroups

                Rectangle {
                    id: card
                    required property var modelData
                    objectName: "bar-defaults-group-" + modelData.id
                    width: parent.width
                    height: rows.implicitHeight + 24
                    radius: 12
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
                            Text {
                                width: parent.width * .42
                                elide: Text.ElideRight
                                text: card.modelData.title
                                color: Theme.text
                                font.family: "Google Sans Flex"
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Text {
                                x: parent.width * .44
                                y: 2
                                text: Language.tr("Predeterminado", "Default")
                                color: Theme.muted
                                font.family: "Google Sans Flex"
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
                                objectName: "bar-defaults-row-" + modelData.id
                                width: rows.width
                                height: line.modelData.changed ? 52 : 34

                                Rectangle {
                                    visible: line.index > 0
                                    width: parent.width
                                    height: 1
                                    color: Appearance.divider
                                }
                                Text {
                                    y: 9
                                    width: parent.width * .42
                                    elide: Text.ElideRight
                                    text: line.modelData.label
                                    color: Theme.text
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 12
                                }
                                Text {
                                    x: parent.width * .44
                                    y: 9
                                    width: parent.width - x
                                    elide: Text.ElideRight
                                    text: line.modelData.defaultValue
                                    color: Theme.muted
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 12
                                    Accessible.name: Language.tr("Predeterminado: ", "Default: ") + line.modelData.defaultValue
                                }
                                Rectangle {
                                    objectName: "bar-defaults-current-" + line.modelData.id
                                    visible: line.modelData.changed
                                    x: parent.width * .44 - 6
                                    y: 27
                                    width: Math.min(parent.width - x, current.implicitWidth + 12)
                                    height: 20
                                    radius: 6
                                    color: Theme.alpha(Theme.accent, .16)
                                    Text {
                                        id: current
                                        x: 6
                                        width: parent.width - 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: Language.tr("Ahora: ", "Now: ") + line.modelData.currentValue
                                        color: Theme.accent
                                        font.family: "Google Sans Flex"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
