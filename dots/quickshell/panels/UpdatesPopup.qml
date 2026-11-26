pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

AnimatedPopup {
    id: popup
    required property var barWindow
    required property var state
    property real positionX: 0
    property string sourceFilter: ""
    onSourceFilterChanged: packages.contentY = 0
    onVisibleChanged: if (!visible) sourceFilter = ""
    readonly property var packageRows: ["repo", "aur"].filter(source => !sourceFilter || sourceFilter === source).reduce((rows, source) => rows
        .concat([{header: true, source: source}])
        .concat(state.packages.filter(item => item.source === source)), [])
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: Math.min(420, barWindow.screen.width - 24)
    implicitHeight: Math.min(580, barWindow.screen.height - barWindow.height - 100)
    color: "transparent"
    visible: false
    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        color: Appearance.panel
        border.color: Appearance.hairline
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 20; y: 20
            text: Language.t("Actualizaciones de Arch Linux")
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            color: Theme.text
        }
        ChoiceChip {
            anchors.right: parent.right; anchors.rightMargin: 20; y: 16
            width: 28; text: "×"
            onClicked: popup.visible = false
        }
        Row {
            id: sourceFilters
            x: 20; y: 60; width: parent.width - 40
            spacing: 8
            Repeater {
                model: ["repo", "aur"]
                ChoiceChip {
                    id: sourceButton
                    required property string modelData
                    width: (sourceFilters.width - sourceFilters.spacing) / 2
                    implicitHeight: 28
                    text: popup.state.sourceTitle(modelData) + " · " + popup.state.countLabel(modelData)
                    chosen: popup.sourceFilter === modelData
                    Accessible.name: text + " · " + Language.t(popup.sourceFilter === modelData ? "Mostrar todas las fuentes" : "Mostrar solo esta fuente")
                    Accessible.checkable: true
                    Accessible.checked: popup.sourceFilter === modelData
                    activeFocusOnTab: true
                    onClicked: popup.sourceFilter = popup.sourceFilter === modelData ? "" : modelData
                }
            }
        }
        Text {
            id: message
            x: 20; y: 102; width: parent.width - 40
            text: popup.state.error ? Language.t(popup.state.known || popup.state.count ? "Se conserva la última lista disponible" : "No se pudo completar la comprobación") + "\n" + popup.state.error
                : popup.state.upgrading ? popup.state.upgradeLabel
                : popup.state.busy ? Language.t("Comprobando…")
                : !popup.state.known ? Language.t("Esperando la primera comprobación")
                : !popup.state.count ? Language.t("No hay actualizaciones en las fuentes comprobadas") : ""
            visible: !!text
            textFormat: Text.PlainText
            color: popup.state.error ? Theme.red : Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 12
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
        }
        ListView {
            id: packages
            x: 20; y: message.visible ? message.y + message.implicitHeight + 12 : 102
            width: parent.width - 40; height: Math.max(0, parent.height - y - 92)
            clip: true; spacing: 8
            model: popup.packageRows
            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                background: Item {}
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool header: !!modelData.header
                readonly property bool emptySource: popup.state.countFor(modelData.source) === 0
                width: packages.width - 6
                height: header ? (emptySource ? 60 : 34) : 58
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
                color: header ? Appearance.selection : Appearance.control
                required property int index
                Text {
                    x: 9; y: row.header ? 9 : 7; width: parent.width - 75
                    text: row.header ? popup.state.sourceTitle(row.modelData.source) : row.modelData.name
                    textFormat: Text.PlainText
                    font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
                    color: Theme.text; elide: Text.ElideRight
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 9; y: 8
                    text: row.header ? popup.state.countLabel(row.modelData.source)
                        : row.modelData.source === "aur" ? (popup.state.snapshot.aurHelper || "yay") : "pacman"
                    font.family: Appearance.uiFont; font.pixelSize: row.header ? 13 : 10
                    font.bold: row.header; color: row.header ? Theme.text : Theme.muted
                }
                Text {
                    x: 9; y: 30; width: parent.width - 18
                    visible: !row.header || row.emptySource
                    text: row.header ? popup.state.sourceEmptyText(row.modelData.source)
                        : row.modelData.oldVersion + " → " + row.modelData.newVersion
                    textFormat: Text.PlainText
                    font.family: Appearance.uiFont; font.pixelSize: 11
                    color: Theme.muted; elide: Text.ElideMiddle
                }
            }
        }
        Text {
            x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 58
            width: parent.width - 40
            text: popup.state.snapshot.checkedAt ? Language.t("Última consulta") + ": "
                + Qt.formatDateTime(new Date(popup.state.snapshot.checkedAt * 1000), "dd/MM HH:mm") : ""
            font.family: Appearance.uiFont; font.pixelSize: 11; color: Theme.muted
        }
        Row {
            x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            spacing: 8
            ChoiceChip {
                text: popup.state.busy ? Language.t("Comprobando…") : "↻ " + Language.t("Comprobar ahora")
                enabled: !popup.state.busy && !popup.state.upgrading
                activeFocusOnTab: true
                onClicked: popup.state.refresh(true)
            }
            ChoiceChip {
                // pacman -Syu, then the AUR helper; sudo asks through the password prompt.
                text: popup.state.upgrading ? popup.state.upgradeLabel : "⇣ " + Language.tr("Actualizar", "Update")
                chosen: !popup.state.upgrading && popup.state.count > 0
                enabled: !popup.state.busy && !popup.state.upgrading
                activeFocusOnTab: true
                Accessible.name: Language.tr("Instalar las actualizaciones de Arch y AUR", "Install the Arch and AUR updates")
                onClicked: popup.state.upgrade("")
            }
        }
    }
}
