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
    readonly property int repoCount: state.packages.filter(item => item.source === "repo").length
    readonly property int aurCount: state.packages.filter(item => item.source === "aur").length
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
        Text {
            x: 14; y: 43; width: parent.width - 28
            text: Language.t("Repositorios") + ": " + popup.repoCount + " · AUR: " + (popup.state.snapshot.sources?.aur?.available ? popup.aurCount : "—")
            color: Theme.muted; font.family: "Google Sans Flex"; font.pixelSize: 12
        }
        Text {
            id: message
            x: 14; y: 65; width: parent.width - 28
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
            x: 10; y: message.visible ? message.y + message.implicitHeight + 12 : 66
            width: parent.width - 20; height: Math.max(0, parent.height - y - 85)
            clip: true; spacing: 3
            model: popup.state.packages
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                id: row
                required property var modelData
                width: packages.width; height: 58; radius: 7
                color: index % 2 ? "transparent" : Theme.alpha(Theme.text, 0.035)
                required property int index
                Text {
                    x: 9; y: 7; width: parent.width - 65
                    text: row.modelData.name; textFormat: Text.PlainText
                    font.family: "Google Sans Flex"; font.pixelSize: 13; font.bold: true
                    color: Theme.text; elide: Text.ElideRight
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 9; y: 8
                    text: row.modelData.source === "aur" ? "AUR" : "Arch"
                    font.family: "Google Sans Flex"; font.pixelSize: 10; color: Theme.muted
                }
                Text {
                    x: 9; y: 30; width: parent.width - 18
                    text: row.modelData.oldVersion + " → " + row.modelData.newVersion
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
