pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../services/DesktopLayout.js" as Layout

// A translucent group created by "Organise desktop"; scrolls when it holds
// more files than fit.
Rectangle {
    id: collection

    required property string category
    required property string title
    required property var entries
    required property var controller
    property real cellWidth: 94
    property real cellHeight: 124
    property real iconSize: 48
    property bool collapsed: false
    property bool dropTarget: false
    readonly property alias view: grid
    readonly property var byName: {
        const result = {};
        for (const entry of entries) result[entry.name] = entry;
        return result;
    }
    // A keyed model keeps delegates and the scroll position across updates.
    ListModel { id: names }
    onEntriesChanged: Layout.syncNames(names, entries.map(entry => entry.name))
    Component.onCompleted: Layout.syncNames(names, entries.map(entry => entry.name))

    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 12)
    color: Theme.alpha(Theme.background, Appearance.light ? .46 : .40)
    border.width: dropTarget ? 1 : 0
    border.color: Theme.accent
    clip: true

    SurfaceEdge {
        anchors.fill: parent
        radius: parent.radius
        strength: .7
    }

    // Returns the item under a point given in this collection's coordinates.
    function entryAt(x, y) {
        const p = grid.mapFromItem(collection, x, y);
        const index = grid.indexAt(p.x + grid.contentX, p.y + grid.contentY);
        return index >= 0 && index < names.count ? byName[names.get(index).name] || null : null;
    }

    MouseArea {
        id: background
        // Empty space inside a collection still belongs to the desktop gestures.
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: event => collection.controller.backgroundPressed(background, event)
        onPositionChanged: event => collection.controller.backgroundMoved(background, event)
        onReleased: event => collection.controller.backgroundReleased(background, event)
    }

    Text {
        x: 14
        y: 0
        height: 34
        width: parent.width - 60
        verticalAlignment: Text.AlignVCenter
        text: collection.title
        elide: Text.ElideRight
        font.family: Appearance.uiFont
        font.pixelSize: 13
        font.bold: true
        color: Theme.text
        textFormat: Text.PlainText
    }
    AbstractButton {
        id: more
        objectName: "desktop-collection-more-" + collection.category
        x: parent.width - width - 8
        y: 5
        width: 24
        height: 24
        Accessible.name: Language.tr("Opciones de la colección", "Collection options")
        onClicked: collection.controller.collectionMenu(collection, more)
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 12
            color: more.down ? Appearance.pressed : more.hovered ? Appearance.hover : "transparent"
            border.width: 1
            border.color: Theme.alpha(Theme.text, .45)
        }
        contentItem: Text {
            text: "more_horiz"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 17
            color: Theme.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    GridView {
        id: grid
        objectName: "desktop-collection-grid-" + collection.category
        visible: !collection.collapsed
        x: 8
        y: 34
        width: parent.width - 16
        height: parent.height - y - 6
        cellWidth: collection.cellWidth
        cellHeight: collection.cellHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Icons own their drags; the wheel scrolls through the rest.
        interactive: !collection.controller.dragging && !collection.controller.banding
        model: names
        ScrollBar.vertical: ScrollBar {
            policy: grid.contentHeight > grid.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        }
        delegate: DesktopIcon {
            required property string name
            item: collection.byName[name] || null
            controller: collection.controller
            inCollection: true
            width: collection.cellWidth
            height: collection.cellHeight
            iconSize: collection.iconSize
            selected: !!collection.controller.selected[name]
            dimmed: collection.controller.dragging && !!collection.controller.dragSet[name] || collection.controller.cutNames.includes(name)
            dropTarget: collection.controller.dropFolder === name
            renaming: collection.controller.renamingName === name
        }
    }
}
