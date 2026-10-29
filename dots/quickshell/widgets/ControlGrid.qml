pragma ComponentBehavior: Bound
import QtQuick
import "../core/ControlLayout.js" as Layout

// Keep delegates keyed by control ID. Replacing an array model on every saved
// shape would destroy the old items, leaving nothing for Behaviors to animate.
Item {
    id: grid
    required property var provider
    property var entries: []
    property bool editing: false
    property bool ready: false
    readonly property var arrangement: Layout.pack(entries, width)
    height: arrangement.height
    signal triggered(string id)
    signal detailsRequested(string id)
    signal menuRequested(string id)
    signal valueCommitted(string id, real value)
    signal mediaCommand(string id, string command)
    signal resizeRequested(string id, string shape)
    signal removed(string id)
    signal dragBegin(string id, var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragEnd(var item, real x, real y)
    signal geometryChanged
    function notifyGeometry() {
        geometryChanged();
    }
    function synchronize() {
        if (!rows)
            return;
        const ids = entries.map(entry => entry.id);
        for (let i = 0; i < ids.length; i++) {
            let index = -1;
            for (let j = i; j < rows.count; j++)
                if (rows.get(j).entryId === ids[i]) {
                    index = j;
                    break;
                }
            if (index < 0)
                rows.insert(i, {
                    entryId: ids[i]
                });
            else if (index !== i)
                rows.move(index, i, 1);
        }
        while (rows.count > ids.length)
            rows.remove(rows.count - 1);
        Qt.callLater(notifyGeometry);
    }
    function itemFor(id) {
        for (let i = 0; i < tiles.count; i++)
            if (tiles.itemAt(i)?.controlId === id)
                return tiles.itemAt(i);
        return null;
    }
    function currentBoxes() {
        const result = [];
        for (let i = 0; i < tiles.count; i++) {
            const tile = tiles.itemAt(i);
            if (tile)
                result.push({
                    id: tile.controlId,
                    x: tile.x,
                    y: tile.y,
                    width: tile.width,
                    height: tile.height
                });
        }
        return result;
    }
    onEntriesChanged: synchronize()
    onHeightChanged: Qt.callLater(notifyGeometry)
    Component.onCompleted: {
        synchronize();
        Qt.callLater(() => ready = true);
    }
    Behavior on height {
        enabled: grid.ready && grid.visible
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }
    ListModel {
        id: rows
    }
    Repeater {
        id: tiles
        model: rows
        ControlTile {
            id: tile
            required property string entryId
            readonly property var box: grid.arrangement.boxes.find(b => b.id === entryId) || ({
                    x: 0,
                    y: 0,
                    width: 1,
                    height: 1
                })
            controlId: entryId
            shape: grid.entries.find(entry => entry.id === entryId)?.shape || "circle"
            info: grid.provider.dataFor(controlId)
            editing: grid.editing
            x: box.x
            y: box.y
            width: box.width
            height: box.height
            onXChanged: Qt.callLater(grid.notifyGeometry)
            onYChanged: Qt.callLater(grid.notifyGeometry)
            onWidthChanged: Qt.callLater(grid.notifyGeometry)
            onHeightChanged: Qt.callLater(grid.notifyGeometry)
            Behavior on x {
                enabled: grid.ready && grid.visible
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: grid.ready && grid.visible
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            onTriggered: grid.triggered(controlId)
            onDetailsRequested: grid.detailsRequested(controlId)
            onMenuRequested: grid.menuRequested(controlId)
            onValueCommitted: value => grid.valueCommitted(controlId, value)
            onMediaCommand: command => grid.mediaCommand(controlId, command)
            onResizeRequested: shape => grid.resizeRequested(controlId, shape)
            onRemoved: grid.removed(controlId)
            onDragBegin: (item, x, y) => grid.dragBegin(controlId, item, x, y)
            onDragMove: (item, x, y) => grid.dragMove(item, x, y)
            onDragEnd: (item, x, y) => grid.dragEnd(item, x, y)
        }
    }
}
