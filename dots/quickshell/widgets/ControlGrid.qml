pragma ComponentBehavior: Bound
import QtQuick
import "../core"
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
    // While a corner is being dragged: {id, shape} and the box it would take
    // after release, which is not always where the control is now.
    property var resizing: null
    // While a control is carried over the grid: the others make room for it, and `landing` is its place.
    property string movingId: ""
    property string movingShape: "circle"
    property string movingBefore: ""
    readonly property var settled: movingId ? Layout.pack(Layout.placed(entries, {id: movingId, shape: movingShape}, movingBefore), width) : arrangement
    readonly property var landing: movingId ? settled.boxes.find(box => box.id === movingId) : resizing ? Layout.pack(entries.map(entry => entry.id === resizing.id ? {id: entry.id, shape: resizing.shape} : entry), width).boxes.find(box => box.id === resizing.id) ?? null : null
    readonly property real cell: (width - 24) / 4
    height: landing ? Math.max(arrangement.height, settled.height, landing.y + landing.height) : arrangement.height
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
    onEntriesChanged: {
        resizing = null;
        synchronize();
    }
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
            // The carried one stays, unseen, under the pointer that holds it.
            vacated: grid.movingId === entryId
            readonly property var box: (vacated ? grid.arrangement : grid.settled).boxes.find(b => b.id === entryId) || ({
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
                enabled: grid.ready && grid.visible && !tile.vacated
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: grid.ready && grid.visible && !tile.vacated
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
            onResizePreview: shape => grid.resizing = shape ? {id: controlId, shape: shape} : null
            onRemoved: grid.removed(controlId)
            onDragBegin: (item, x, y) => grid.dragBegin(controlId, item, x, y)
            onDragMove: (item, x, y) => grid.dragMove(item, x, y)
            onDragEnd: (item, x, y) => grid.dragEnd(item, x, y)
        }
    }
    // The space a control is about to take, over the empty cells when it is being resized.
    Item {
        id: preview
        // It appears in its place, and only then moves from one to another.
        property bool gliding: false
        onVisibleChanged: {
            gliding = false;
            if (visible)
                Qt.callLater(() => gliding = visible);
        }
        objectName: "resize-preview"
        anchors.fill: parent
        z: 10
        visible: grid.landing !== null
        Repeater {
            model: grid.resizing ? Math.ceil((grid.height + 8) / (grid.cell + 8)) * 4 : 0
            Rectangle {
                required property int index
                x: (index % 4) * (grid.cell + 8)
                y: Math.floor(index / 4) * (grid.cell + 8)
                width: grid.cell
                height: grid.cell
                radius: DesktopStyle.i3 ? 0 : 14
                color: Theme.alpha(Theme.background, .45)
                border.width: 1
                border.color: Theme.alpha(Theme.text, .35)
            }
        }
        Rectangle {
            id: footprint
            readonly property var box: grid.landing || ({x: 0, y: 0, width: 0, height: 0})
            readonly property int across: Math.round((box.width + 8) / (grid.cell + 8))
            readonly property int down: Math.round((box.height + 8) / (grid.cell + 8))
            objectName: "resize-footprint"
            x: box.x
            y: box.y
            width: box.width
            height: box.height
            radius: DesktopStyle.i3 ? 0 : down > 1 ? 20 : height / 2
            color: Theme.alpha(Theme.accent, .45)
            border.width: 3
            border.color: Theme.accent
            Behavior on x { enabled: preview.gliding; NumberAnimation { duration: 120 } }
            Behavior on y { enabled: preview.gliding; NumberAnimation { duration: 120 } }
            Behavior on width { enabled: preview.gliding; NumberAnimation { duration: 120 } }
            Behavior on height { enabled: preview.gliding; NumberAnimation { duration: 120 } }
            Rectangle {
                visible: grid.resizing !== null
                anchors.centerIn: parent
                width: size.implicitWidth + 18
                height: size.implicitHeight + 8
                radius: DesktopStyle.i3 ? 0 : height / 2
                color: Theme.background
                Text {
                    id: size
                    objectName: "resize-size"
                    anchors.centerIn: parent
                    text: footprint.across + " × " + footprint.down
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 15
                    font.bold: true
                }
            }
        }
    }
}
