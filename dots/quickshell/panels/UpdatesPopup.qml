pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PopupWindow {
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
    anchor.rect.y: barWindow.height + 6
    implicitWidth: Math.min(410, barWindow.screen.width - 24)
    implicitHeight: Math.min(530, barWindow.screen.height - barWindow.height - 24)
    color: "transparent"
    grabFocus: true
    visible: false
    GlassSurface {
        anchors.fill: parent
        color: Appearance.panel
        border.color: Appearance.hairline
        radius: 12
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 14; y: 14
            text: Language.t("Actualizaciones de Arch Linux")
            font.family: "Google Sans Flex"; font.pixelSize: 16; font.bold: true
            color: Theme.text
        }
        StatusTile {
            anchors.right: parent.right; anchors.rightMargin: 9; y: 10
            icon: "close"; interactive: true
            tooltipText: Language.t("Cerrar")
            onClicked: popup.visible = false
        }
        Row {
            id: sourceFilters
            x: 14; y: 42; width: parent.width - 28
            spacing: 8
            Repeater {
                model: ["repo", "aur"]
                StatusTile {
                    id: sourceButton
                    required property string modelData
                    width: (sourceFilters.width - sourceFilters.spacing) / 2
                    implicitHeight: 26
                    label: popup.state.sourceTitle(modelData) + " · " + popup.state.countLabel(modelData)
                    interactive: true
                    fill: popup.sourceFilter === modelData ? Theme.alpha(Theme.accent, 0.20) : Appearance.card
                    ink: Theme.text
                    tooltipText: Language.t(popup.sourceFilter === modelData ? "Mostrar todas las fuentes" : "Mostrar solo esta fuente")
                    Accessible.name: label + " · " + tooltipText
                    Accessible.checkable: true
                    Accessible.checked: popup.sourceFilter === modelData
                    activeFocusOnTab: true
                    outline: activeFocus ? Theme.accent : "transparent"
                    Keys.onSpacePressed: sourceButton.clicked()
                    Keys.onReturnPressed: sourceButton.clicked()
                    onClicked: popup.sourceFilter = popup.sourceFilter === modelData ? "" : modelData
                }
            }
        }
        Text {
            id: message
            x: 14; y: 79; width: parent.width - 28
            text: popup.state.error ? Language.t(popup.state.known || popup.state.count ? "Se conserva la última lista disponible" : "No se pudo completar la comprobación") + "\n" + popup.state.error
                : popup.state.busy ? Language.t("Comprobando…")
                : !popup.state.known ? Language.t("Esperando la primera comprobación")
                : !popup.state.count ? Language.t("No hay actualizaciones en las fuentes comprobadas") : ""
            visible: !!text
            textFormat: Text.PlainText
            color: popup.state.error ? Theme.red : Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 12
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
        }
        ListView {
            id: packages
            x: 10; y: message.visible ? message.y + message.implicitHeight + 12 : 79
            width: parent.width - 20; height: Math.max(0, parent.height - y - 85)
            clip: true; spacing: 3
            model: popup.packageRows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool header: !!modelData.header
                readonly property bool emptySource: popup.state.countFor(modelData.source) === 0
                width: packages.width
                height: header ? (emptySource ? 60 : 34) : 58
                radius: 7
                color: header ? Theme.alpha(Theme.accent, 0.10) : index % 2 ? "transparent" : Theme.alpha(Theme.text, 0.035)
                required property int index
                Text {
                    x: 9; y: row.header ? 9 : 7; width: parent.width - 75
                    text: row.header ? popup.state.sourceTitle(row.modelData.source) : row.modelData.name
                    textFormat: Text.PlainText
                    font.family: "Google Sans Flex"; font.pixelSize: 13; font.bold: true
                    color: Theme.text; elide: Text.ElideRight
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 9; y: 8
                    text: row.header ? popup.state.countLabel(row.modelData.source)
                        : row.modelData.source === "aur" ? (popup.state.snapshot.aurHelper || "yay") : "pacman"
                    font.family: "Google Sans Flex"; font.pixelSize: row.header ? 13 : 10
                    font.bold: row.header; color: row.header ? Theme.text : Theme.muted
                }
                Text {
                    x: 9; y: 30; width: parent.width - 18
                    visible: !row.header || row.emptySource
                    text: row.header ? popup.state.sourceEmptyText(row.modelData.source)
                        : row.modelData.oldVersion + " → " + row.modelData.newVersion
                    textFormat: Text.PlainText
                    font.family: "Google Sans Flex"; font.pixelSize: 11
                    color: Theme.muted; elide: Text.ElideMiddle
                }
            }
        }
        Text {
            x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 49
            width: parent.width - 28
            text: popup.state.snapshot.checkedAt ? Language.t("Última consulta") + ": "
                + Qt.formatDateTime(new Date(popup.state.snapshot.checkedAt * 1000), "dd/MM HH:mm") : ""
            font.family: "Google Sans Flex"; font.pixelSize: 11; color: Theme.muted
        }
        StatusTile {
            x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
            icon: popup.state.busy ? "hourglass_empty" : "refresh"
            label: popup.state.busy ? Language.t("Comprobando…") : Language.t("Comprobar ahora")
            interactive: !popup.state.busy
            onClicked: popup.state.refresh(true)
        }
    }
}
