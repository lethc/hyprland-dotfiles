pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"

Rectangle {
    id: card
    required property var controller
    required property var record
    readonly property var windows: controller.matches.filter(window => controller.workspaceName(window) === record.name)
    readonly property bool current: record.name === controller.barWindow.taskWorkspaceName
    readonly property int shown: Math.min(windows.length, 6)
    color: drop.containsDrag ? Appearance.selection : current ? Theme.alpha(Theme.text, 0.075) : Appearance.card
    border.width: 1
    border.color: drop.containsDrag ? Theme.accent : current ? Theme.alpha(Theme.text, 0.34) : Appearance.hairline
    radius: 10

    MouseArea {
        anchors.fill: parent
        onClicked: card.controller.destinationName = card.record.name
        onDoubleClicked: card.controller.activateWorkspace(card.record.name)
    }
    Text {
        x: 10
        y: 9
        width: parent.width - 20
        text: card.record.label
        textFormat: Text.PlainText
        color: card.current ? Theme.text : Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 11
        font.bold: card.current
        elide: Text.ElideRight
    }
    Grid {
        id: tiles
        x: 8
        y: 30
        width: parent.width - 16
        height: parent.height - 56
        columns: card.shown <= 1 ? 1 : card.shown <= 4 ? 2 : 3
        spacing: 4
        Repeater {
            model: card.windows.slice(0, 6)
            OverviewWindowTile {
                required property var modelData
                controller: card.controller
                windowData: modelData
                width: (tiles.width - (tiles.columns - 1) * tiles.spacing) / tiles.columns
                height: (tiles.height - (Math.ceil(card.shown / tiles.columns) - 1) * tiles.spacing) / Math.max(1, Math.ceil(card.shown / tiles.columns))
            }
        }
    }
    Text {
        anchors.centerIn: tiles
        text: card.record.count && card.controller.query.length ? Language.t("Sin coincidencias") : Language.t("Arrastra una ventana aquí")
        visible: card.shown === 0
        color: Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
    Text {
        x: 10
        y: parent.height - 20
        width: parent.width - 20
        text: card.windows.length > 6 ? Language.t("Ver las ") + card.windows.length + Language.t(" ventanas…") : card.current ? Language.t("Espacio actual · Ver lista") : Language.t("Ver lista")
        color: Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 10
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: card.controller.showWorkspaceList(card.record.name)
        }
    }
    DropArea {
        id: drop
        anchors.fill: parent
        keys: ["workspace-window"]
        onEntered: event => {
            event.accepted = !card.controller.busy && event.source?.payload?.expectedWorkspace !== card.record.name;
        }
        onDropped: event => {
            if (event.source?.payload && !card.controller.busy) {
                const payload = Object.assign({}, event.source.payload);
                event.acceptProposedAction();
                Qt.callLater(() => card.controller.movePayload(payload, card.record.name));
            }
        }
    }
}
