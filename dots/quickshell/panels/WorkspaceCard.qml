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
    color: drop.containsDrag ? Appearance.selection : current || hover.hovered ? Appearance.hover : Appearance.control
    border.width: 0
    radius: 14
    SurfaceEdge {
        anchors.fill: parent
        radius: card.radius
        strength: .55
    }
    Behavior on color {
        ColorAnimation {
            duration: 120
        }
    }
    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        onClicked: card.controller.destinationName = card.record.name
        onDoubleClicked: card.controller.activateWorkspace(card.record.name)
    }
    Text {
        x: 12
        y: 11
        width: parent.width - 72
        text: card.record.label
        textFormat: Text.PlainText
        color: card.current ? Theme.text : Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 12
        font.bold: card.current
        elide: Text.ElideRight
    }
    Grid {
        id: tiles
        x: 10
        y: 36
        width: parent.width - 20
        height: parent.height - 46
        columns: card.shown <= 1 ? 1 : card.shown <= 4 ? 2 : 3
        spacing: 6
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
    Rectangle {
        width: 5
        height: 5
        radius: 3
        x: parent.width - 23
        y: 17
        color: Theme.accent
        visible: card.current && !hover.hovered
    }
    Text {
        anchors.centerIn: tiles
        text: "add"
        visible: card.shown === 0 && !hover.hovered && !card.controller.dragActive
        color: Theme.alpha(Theme.muted, 0.28)
        font.family: "Material Symbols Rounded"
        font.pixelSize: 22
    }
    Text {
        anchors.centerIn: tiles
        width: tiles.width - 16
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: card.record.count && card.controller.query.length ? Language.t("Sin coincidencias") : Language.t("Arrastra una ventana aquí")
        visible: card.shown === 0 && (hover.hovered || card.controller.dragActive)
        color: Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
    Rectangle {
        id: listButton
        Accessible.role: Accessible.Button
        Accessible.name: Language.t("Ver lista")
        x: parent.width - 38
        y: 5
        width: 30
        height: 28
        radius: 8
        color: listMouse.containsMouse ? Appearance.hover : "transparent"
        visible: hover.hovered
        Text {
            anchors.centerIn: parent
            text: "format_list_bulleted"
            color: Theme.muted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
        }
        MouseArea {
            id: listMouse
            anchors.fill: parent
            hoverEnabled: true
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
