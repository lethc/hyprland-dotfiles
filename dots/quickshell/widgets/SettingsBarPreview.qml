pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/BarPreview.js" as Preview

Rectangle {
    id: preview
    required property string output
    required property var provider
    property string movingKey: ""
    readonly property var detectedLeft: BarLayout.previews[output]?.left || BarLayout.arrange(Preview.leftItems(Language.english).map(e => e.key), "left", output).map(key => Preview.leftItems(Language.english).find(e => e.key === key))
    readonly property var detectedRight: BarLayout.previews[output]?.right || BarLayout.arrangeOutput(ControlCenter.barIdsFor(output).map(id => ControlCenter.barKey(id)), "right", output).map(key => {
        const id = ControlCenter.controlIdForKey(key), info = provider.dataFor(id);
        return {
            key,
            id,
            name: info.name,
            icon: info.icon,
            iconSource: info.iconSource
        };
    })
    property var leftItems: []
    property var rightItems: []
    property bool pointerHeld: false
    function syncItems() {
        if (pointerHeld || !detectedLeft || !detectedRight)
            return;
        if (JSON.stringify(leftItems) !== JSON.stringify(detectedLeft))
            leftItems = detectedLeft;
        if (JSON.stringify(rightItems) !== JSON.stringify(detectedRight))
            rightItems = detectedRight;
    }
    onDetectedLeftChanged: syncItems()
    onDetectedRightChanged: syncItems()
    Component.onCompleted: syncItems()
    // Keep the delegate holding the grab alive through metadata/IPC refreshes.
    onPointerHeldChanged: if (!pointerHeld)
        Qt.callLater(syncItems)
    signal dragBegin(var entry, var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragEnd(var item, real x, real y)
    signal dragCancel
    color: Theme.alpha(Theme.blue, .12)
    radius: DesktopStyle.i3 ? 0 : 6
    function itemWidth(entry) {
        return entry.label ? Math.max(22, Math.min(66, entry.label.length * 5 + 10)) : 22;
    }
    function naturalWidth(items) {
        return items.reduce((total, item) => total + itemWidth(item) + 2, 0);
    }
    function items(side) {
        return side === "left" ? leftItems : rightItems;
    }
    function target(x, y, sourceSide) {
        const point = canvas.mapFromItem(preview, x, y);
        if (x < 0 || x >= width || y < bar.y || y >= bar.y + bar.height)
            return null;
        const midpoint = (leftList.width + rightList.x) / 2;
        const side = point.x < midpoint ? "left" : "right";
        if (sourceSide && sourceSide !== side)
            return null;
        const list = side === "left" ? leftList : rightList;
        const p = list.mapFromItem(preview, x, y), entries = items(side);
        let index = list.indexAt(p.x, 12);
        if (index >= 0) {
            const item = list.itemAtIndex(index);
            if (item && p.x > item.x + item.width / 2)
                ++index;
        }
        return {
            side,
            before: index >= 0 ? entries[index]?.key || "" : "",
            beforeId: index >= 0 ? entries[index]?.id || "" : ""
        };
    }
    function openMenu(entry, item, x, y) {
        const p = item.mapToItem(preview, x, y);
        context.entry = entry;
        context.popup(p.x, p.y);
    }
    Rectangle {
        x: 20
        y: 22
        width: parent.width * .25
        height: 28
        radius: DesktopStyle.i3 ? 0 : 4
        color: Theme.alpha(Theme.surface, .6)
    }
    Rectangle {
        id: bar
        width: parent.width
        height: 32
        y: DesktopStyle.bottom ? parent.height - height : 0
        color: Appearance.bar
        radius: DesktopStyle.i3 ? 0 : 4
        clip: true
        MouseArea {
            id: backgroundMouse
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: event => preview.openMenu(null, backgroundMouse, event.x, event.y)
        }
        Item {
            id: canvas
            width: Math.max(bar.width, preview.naturalWidth(preview.leftItems) + preview.naturalWidth(preview.rightItems) + 24)
            height: 32
            scale: bar.width / width
            transformOrigin: Item.TopLeft
            ListView {
                id: leftList
                x: 4
                y: 2
                height: 28
                width: preview.naturalWidth(preview.leftItems)
                orientation: ListView.Horizontal
                spacing: 2
                interactive: false
                model: preview.leftItems
                delegate: entryDelegate
            }
            ListView {
                id: rightList
                x: parent.width - width - 4
                y: 2
                height: 28
                width: preview.naturalWidth(preview.rightItems)
                orientation: ListView.Horizontal
                spacing: 2
                interactive: false
                model: preview.rightItems
                delegate: entryDelegate
            }
        }
    }
    Component {
        id: entryDelegate
        Rectangle {
            id: entry
            required property var modelData
            objectName: modelData.key.startsWith("left:") ? "monitor-left-" + preview.output + "-" + modelData.key : "monitor-control-" + preview.output + "-" + (modelData.id || modelData.key)
            width: preview.itemWidth(modelData)
            height: 26
            radius: DesktopStyle.i3 ? 0 : 5
            color: mouse.containsMouse ? Appearance.hover : "transparent"
            border.width: BarLayout.unlocked ? 1 : 0
            border.color: Theme.alpha(Theme.accent, .35)
            opacity: preview.movingKey === modelData.key ? .35 : 1
            Text {
                anchors.centerIn: parent
                width: parent.width - 4
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: entry.modelData.label || (entry.modelData.iconSource ? "" : entry.modelData.icon || "widgets")
                font.family: entry.modelData.label ? Appearance.uiFont : "Material Symbols Rounded"
                font.pixelSize: entry.modelData.label ? 11 : 16
                color: Theme.text
            }
            Image {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: entry.modelData.iconSource || ""
                smooth: true
                mipmap: true
                fillMode: Image.PreserveAspectFit
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                objectName: "preview-item-handle-" + preview.output + "-" + entry.modelData.key
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point pressPoint
                property bool moving: false
                cursorShape: !BarLayout.unlocked ? Qt.ArrowCursor : moving && pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: event => {
                    preview.pointerHeld = true;
                    pressPoint = Qt.point(event.x, event.y);
                    moving = false;
                }
                onPositionChanged: event => {
                    if (!pressed || pressedButtons !== Qt.LeftButton || !BarLayout.unlocked)
                        return;
                    if (!moving && Math.hypot(event.x - pressPoint.x, event.y - pressPoint.y) > 6) {
                        moving = true;
                        preview.dragBegin(entry.modelData, mouse, event.x, event.y);
                    }
                    if (moving)
                        preview.dragMove(mouse, event.x, event.y);
                }
                onReleased: event => {
                    if (moving) {
                        moving = false;
                        preview.dragEnd(mouse, event.x, event.y);
                    } else if (event.button === Qt.RightButton)
                        preview.openMenu(entry.modelData, mouse, event.x, event.y);
                    preview.pointerHeld = false;
                }
                onCanceled: {
                    preview.pointerHeld = false;
                    moving = false;
                    preview.dragCancel();
                }
            }
            ControlToolTip {
                visible: mouse.containsMouse && !mouse.pressed
                text: entry.modelData.name || ""
            }
        }
    }
    Menu {
        id: context
        objectName:"preview-context-menu"
        property var entry: null
        popupType: Popup.Item
        width: 270
        padding: 6
        background: MenuSurface {
            legacyRadius: 12
            color: Appearance.panel
        }
        MenuItem {
            objectName:"preview-context-edit"
            text: BarLayout.unlocked ? Language.tr("Bloquear posición de los elementos", "Lock item positions") : Language.tr("Permitir mover los elementos", "Allow moving items")
            enabled: BarLayout.ready
            onTriggered: BarLayout.setUnlocked(!BarLayout.unlocked)
            contentItem: Text {
                text: parent.text
                color: Appearance.menuInk(parent.highlighted, Theme.text)
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 6
                color: Appearance.menuFill(parent.highlighted, parent.highlighted ? Appearance.hover : "transparent")
            }
        }
        MenuItem {
            objectName:"preview-context-remove"
            visible: !!context.entry?.id
            height: visible ? implicitHeight : 0
            text: Language.tr("Quitar de esta barra", "Remove from this bar")
            enabled: BarLayout.unlocked
            onTriggered: {
                const id = context.entry.id;
                Qt.callLater(() => ControlCenter.moveBarControl(preview.output, id, "", false));
            }
            contentItem: Text {
                text: parent.text
                color: Appearance.menuInk(parent.highlighted, Theme.text)
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 6
                color: Appearance.menuFill(parent.highlighted, parent.highlighted ? Appearance.hover : "transparent")
            }
        }
    }
}
