pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"
import "WorkspaceOverview.js" as Overview

Rectangle {
    id: card
    required property var controller
    required property var record
    property var monitor: null
    // An empty one: only its name, still a place to drop a window.
    property bool compact: false
    readonly property var windows: Overview.frontFirst(controller.matches.filter(window => controller.workspaceName(window) === record.name))
    readonly property var previewLayout: Overview.previewLayout(previewWindows, monitor, tiles.width, tiles.height, hiddenCount > 0)
    property var previewWindows: []
    readonly property bool current: record.name === controller.barWindow.taskWorkspaceName
    readonly property int shown: previewWindows.length
    // Those left out of the card, behind its «+N».
    readonly property int hiddenCount: windows.length > 6 ? windows.length - 5 : 0
    onWindowsChanged: {
        const preview = windows.slice(0, windows.length > 6 ? 5 : 6);
        // Keep the delegates when an IPC refresh only changes their geometry.
        if (preview.length !== previewWindows.length || preview.some((window, index) => window !== previewWindows[index]))
            previewWindows = preview;
    }
    readonly property bool acceptsMove: drop.containsDrag && controller.dragPayload?.expectedWorkspace !== record.name
    readonly property var swapTarget: drop.containsDrag && !acceptsMove
        ? swapTile(controller.dragPayload, drop.drag.x, drop.drag.y) : null
    color: acceptsMove ? Appearance.uiSelection : current || hover.hovered ? Appearance.uiHover : Appearance.uiControl
    border.width: 0
    radius: DesktopStyle.i3 ? 0 : 14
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

    function swapTile(payload, x, y) {
        if (!payload || payload.expectedWorkspace !== record.name)
            return null;
        const tile = tiles.childAt(x - tiles.x, y - tiles.y);
        return tile?.windowData && controller.windowAddress(tile.windowData) !== payload.address
            ? tile : null;
    }

    MouseArea {
        anchors.fill: parent
        // One click goes to the workspace (the switcher closes).
        onClicked: card.controller.activateWorkspace(card.record.name)
    }
    Text {
        x: 12
        y: card.compact ? (parent.height - height) / 2 : 11
        width: parent.width - (card.compact ? 40 : 72)
        text: card.record.label
        textFormat: Text.PlainText
        color: card.current ? Appearance.uiText : Appearance.uiMuted
        font.family: Appearance.uiFont
        font.pixelSize: 12
        font.bold: card.current
        elide: Text.ElideRight
    }
    Item {
        id: tiles
        x: 10
        y: 36
        width: parent.width - 20
        height: parent.height - 46
        Repeater {
            model: card.previewWindows
            OverviewWindowTile {
                id: windowTile
                required property var modelData
                required property int index
                readonly property var frame: card.previewLayout[index]
                controller: card.controller
                windowData: modelData
                swapTarget: card.swapTarget === windowTile
                x: frame?.x ?? 0
                y: frame?.y ?? 0
                width: frame?.width ?? 0
                height: frame?.height ?? 0
                z: frame?.z ?? 0
            }
        }
        Rectangle {
            id: moreButton
            readonly property var frame: card.hiddenCount > 0 ? card.previewLayout[card.shown] : null
            objectName: "more-windows"
            visible: !!frame
            x: frame?.x ?? 0
            y: frame?.y ?? 0
            width: frame?.width ?? 0
            height: frame?.height ?? 0
            radius: DesktopStyle.i3 ? 0 : 10
            color: moreMouse.containsMouse ? Appearance.uiHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: Language.t("Ver lista")
            Text {
                anchors.centerIn: parent
                text: "+" + card.hiddenCount
                color: moreMouse.containsMouse ? Appearance.uiText : Appearance.uiMuted
                font.family: Appearance.uiFont
                font.pixelSize: 14
                font.bold: true
            }
            MouseArea {
                id: moreMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.controller.showWorkspaceList(card.record.name)
            }
        }
    }
    Rectangle {
        width: 5
        height: 5
        radius: DesktopStyle.i3 ? 0 : 3
        x: parent.width - 23
        y: 17
        color: Appearance.uiAccent
        visible: card.current && !hover.hovered && !card.compact
    }
    Text {
        x: card.compact ? parent.width - width - 10 : tiles.x + (tiles.width - width) / 2
        y: card.compact ? (parent.height - height) / 2 : tiles.y + (tiles.height - height) / 2
        text: "add"
        visible: card.shown === 0 && (card.compact || !hover.hovered && !card.controller.dragActive)
        color: Theme.alpha(Appearance.uiMuted, 0.28)
        font.family: "Material Symbols Rounded"
        font.pixelSize: card.compact ? 16 : 22
    }
    Text {
        anchors.centerIn: tiles
        width: tiles.width - 16
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: card.record.count && card.controller.query.length ? Language.t("Sin coincidencias") : Language.t("Arrastra una ventana aquí")
        visible: !card.compact && card.shown === 0 && (hover.hovered || card.controller.dragActive)
        color: Appearance.uiMuted
        font.family: Appearance.uiFont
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
        radius: DesktopStyle.i3 ? 0 : 8
        color: listMouse.containsMouse ? Appearance.uiHover : "transparent"
        visible: hover.hovered && !card.compact
        Text {
            anchors.centerIn: parent
            text: "format_list_bulleted"
            color: Appearance.uiMuted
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
            event.accepted = !card.controller.busy && !!event.source?.payload;
        }
        onDropped: event => {
            const payload = event.source?.payload;
            const controller = card.controller;
            if (!payload || controller.busy)
                return;
            if (payload.expectedWorkspace !== card.record.name) {
                const destination = card.record.name;
                event.acceptProposedAction();
                Qt.callLater(() => controller.movePayload(payload, destination));
                return;
            }
            const tile = card.swapTile(payload, event.x, event.y);
            const target = tile ? controller.payload(tile.windowData) : null;
            if (!target)
                return;
            event.acceptProposedAction();
            Qt.callLater(() => controller.swapPayload(payload, target));
        }
    }
}
