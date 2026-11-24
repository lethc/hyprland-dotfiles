pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Item {
    id: page
    required property var provider
    required property var monitors
    property string selectedOutput: monitors[0]?.name || ""
    property var drag: null
    property int dragSerial: 0
    signal backRequested
    signal closeRequested
    signal moveRequested
    function cancelDrag() {
        drag = null;
        ++dragSerial;
    }
    onVisibleChanged: if (!visible)
        cancelDrag()
    onMonitorsChanged: {
        if (!monitors.some(m => m.name === selectedOutput))
            selectedOutput = monitors[0]?.name || "";
        if (drag?.output && !monitors.some(m => m.name === drag.output))
            cancelDrag();
    }
    function begin(id, output, item, x, y) {
        if (!ControlCenter.ready || !BarLayout.unlocked || !ControlCenter.meta(id))
            return;
        const p = item.mapToItem(page, x, y);
        drag = {
            id,
            key: ControlCenter.barKey(id),
            side: "right",
            output,
            x: p.x,
            y: p.y,
            token: ++dragSerial
        };
    }
    function beginBar(entry, output, item, x, y) {
        if (!BarLayout.unlocked || !BarLayout.ready)
            return;
        const p = item.mapToItem(page, x, y);
        drag = {
            id: entry.id || "",
            key: entry.key,
            name: entry.name,
            side: entry.key.startsWith("left:") ? "left" : "right",
            output,
            x: p.x,
            y: p.y,
            token: ++dragSerial
        };
    }
    Connections {
        target: BarLayout
        function onUnlockedChanged() {
            if (!BarLayout.unlocked)
                page.cancelDrag();
        }
    }
    function move(item, x, y) {
        if (!drag)
            return;
        const p = item.mapToItem(page, x, y);
        drag = Object.assign({}, drag, {
            x: p.x,
            y: p.y
        });
    }
    function target(x, y) {
        const viewport = displays.mapFromItem(page, x, y);
        if (viewport.x < 0 || viewport.x >= displays.width || viewport.y < 0 || viewport.y >= displays.height)
            return null;
        for (let i = 0; i < monitorCards.count; i++) {
            const card = monitorCards.itemAt(i);
            if (!card)
                continue;
            const p = card.mapFromItem(page, x, y);
            if (p.x >= 0 && p.x < card.width && p.y >= 30 && p.y < 100) {
                const point = card.preview.mapFromItem(page, x, y);
                const target = card.preview.target(point.x, point.y, page.drag?.side || "right");
                if (target)
                    return Object.assign({
                        output: card.modelData.name,
                        preview: card.preview
                    }, target);
            }
        }
        return null;
    }
    function drop(item, x, y) {
        if (!drag)
            return;
        move(item, x, y);
        const request = drag, destination = target(drag.x, drag.y);
        const p = gallery.mapFromItem(page, drag.x, drag.y);
        const remove = request.output && p.x >= 0 && p.y >= 0 && p.x < gallery.width && p.y < gallery.height;
        drag = null;
        Qt.callLater(() => {
            if (request.token !== dragSerial || !page.visible || !BarLayout.unlocked)
                return;
            if (destination && monitors.some(m => m.name === destination.output)) {
                if (!request.id) {
                    if (request.output !== destination.output || request.side !== destination.side)
                        return;
                } else {
                    if (request.output && request.output !== destination.output)
                        ControlCenter.moveBarControl(request.output, request.id, "", false);
                    ControlCenter.moveBarControl(destination.output, request.id, destination.beforeId);
                }
                const keys = destination.preview.items(destination.side).map(e => e.key);
                if (!keys.includes(request.key))
                    keys.push(request.key);
                BarLayout.move(request.key, destination.before, keys, destination.side, destination.output);
                selectedOutput = destination.output;
            } else if (remove && request.id)
                ControlCenter.moveBarControl(request.output, request.id, "", false);
        });
    }
    MouseArea {
        width: parent.width - 92
        height: 54
        cursorShape: Qt.OpenHandCursor
        onPressed: page.moveRequested()
    }
    Text {
        x: 22
        width: Math.max(70, parent.width - 252)
        elide: Text.ElideRight
        y: 20
        text: Language.tr("Controles y monitores", "Controls and monitors")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 17
        font.bold: true
    }
    DesktopButton {
        x: parent.width - 50
        y: 14
        width: 30
        height: 28
        text: "×"
        onClicked: page.closeRequested()
    }
    ChoiceChip {
        objectName: "preview-edit-toggle"
        x: parent.width - 224
        y: 14
        width: 164
        height: 28
        text: BarLayout.unlocked ? Language.tr("Bloquear elementos", "Lock items") : Language.tr("Permitir mover elementos", "Allow moving items")
        enabled: BarLayout.ready && ControlCenter.ready
        chosen: BarLayout.unlocked
        onClicked: BarLayout.setUnlocked(!BarLayout.unlocked)
    }
    Flickable {
        id: displays
        x: 18
        y: 58
        width: parent.width - 36
        height: Math.min(256, Math.max(124, page.monitors.length * 128))
        contentWidth: width
        contentHeight: monitorRow.height
        clip: true
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
        Column {
            id: monitorRow
            width: displays.width
            spacing: 6
            Repeater {
                id: monitorCards
                model: page.monitors
                Rectangle {
                    id: card
                    objectName: "monitor-card-" + modelData.name
                    required property var modelData
                    readonly property alias preview: barPreview
                    readonly property var destination: page.drag ? page.target(page.drag.x, page.drag.y) : null
                    width: displays.width
                    height: 122
                    radius: DesktopStyle.i3 ? 0 : 10
                    color: Appearance.card
                    border.width: 1
                    border.color: page.selectedOutput === modelData.name ? Theme.accent : Appearance.hairline
                    Text {
                        x: 12
                        y: 9
                        width: parent.width - 88
                        text: card.modelData.name + " · " + (card.modelData.width || "") + " × " + (card.modelData.height || "")
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    DesktopButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        y: 5
                        flat: true
                        text: Language.tr("Restablecer", "Reset")
                        font.pixelSize: 10
                        onClicked: {
                            ControlCenter.resetMonitorBar(card.modelData.name);
                            BarLayout.resetMonitor(card.modelData.name);
                        }
                    }
                    SettingsBarPreview {
                        id: barPreview
                        x: 8
                        y: 32
                        width: parent.width - 16
                        height: 64
                        output: card.modelData.name
                        provider: page.provider
                        border.width: card.destination?.output === output ? 2 : 0
                        border.color: Theme.accent
                        movingKey: page.drag?.output === output ? page.drag.key : ""
                        onDragBegin: (entry, item, x, y) => page.beginBar(entry, output, item, x, y)
                        onDragMove: (item, x, y) => page.move(item, x, y)
                        onDragEnd: (item, x, y) => page.drop(item, x, y)
                        onDragCancel: page.cancelDrag()
                    }
                    Text {
                        x: 12
                        y: 102
                        width: parent.width - 24
                        text: page.selectedOutput === card.modelData.name ? Language.tr("Monitor seleccionado", "Selected monitor") : Language.tr("Haz clic para seleccionar", "Click to select")
                        color: Theme.muted
                        font.family: Appearance.uiFont
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
    Text {
        x: 20
        y: 166
        visible: page.monitors.length === 0
        text: Language.tr("No hay monitores conectados", "No connected monitors")
        color: Theme.muted
    }
    ControlGallery {
        id: gallery
        x: 12
        y: displays.y + displays.height + 8
        width: parent.width - 24
        height: Math.max(160, parent.height - y - 12)
        provider: page.provider
        dragEnabled: BarLayout.unlocked
        outputName: page.selectedOutput
        hint: !BarLayout.unlocked ? Language.tr("Activa «Permitir mover elementos» para editar las barras.", "Enable Allow moving items to edit the bars.") : Language.tr("Arrastra a una barra para añadir o reordenar; devuelve aquí un control para quitarlo.", "Drag onto a bar to add or reorder; drag a control back here to remove it.")
        onSelected: id => {
            const output = page.selectedOutput;
            if (BarLayout.unlocked && output && !ControlCenter.inBar(id, output))
                Qt.callLater(() => ControlCenter.moveBarControl(output, id));
        }
        onCloseRequested: page.backRequested()
        onDragBegin: (id, item, x, y) => page.begin(id, "", item, x, y)
        onDragMove: (item, x, y) => page.move(item, x, y)
        onDragEnd: (item, x, y) => page.drop(item, x, y)
        onDragCancel: page.cancelDrag()
    }
    Rectangle {
        visible: !!page.drag
        z: 999
        x: (page.drag?.x || 0) + 12
        y: (page.drag?.y || 0) + 12
        width: Math.min(220, label.implicitWidth + 24)
        height: 34
        radius: DesktopStyle.i3 ? 0 : 8
        color: Theme.accent
        Text {
            id: label
            anchors.centerIn: parent
            width: parent.width - 16
            elide: Text.ElideRight
            text: page.drag?.name || ControlCenter.meta(page.drag?.id || "")?.name || ""
            color: Theme.onAccent
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
    }
}
