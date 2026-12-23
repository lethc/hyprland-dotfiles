pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../core"
import "../core/BarIslands.js" as Islands

// One side of the bar in SettingsBarPreview: its items, that the pointer drags and opens the menu of.
RowLayout {
    id: row

    // SettingsBarPreview, for what the pointer does.
    required property var preview
    property string output: ""
    property string movingKey: ""
    property bool skyline: false
    property bool glazed: false
    property var entries: []
    // The system is drawn as columns, close together.
    property bool columns: false
    readonly property var keys: entries.map(entry => entry.key)
    // The glass behind them (modules/bar/BarIslands.qml).
    readonly property var islands: row.glazed ? Islands.islands(keys) : []

    // The entry a drop at x goes before; none at the end.
    function next(x) {
        for (let i = 0; i < repeater.count; ++i) {
            const item = repeater.itemAt(i);
            if (item && x < item.x + item.width / 2)
                return entries[i] ?? null;
        }
        return null;
    }

    y: row.skyline ? Math.round((Appearance.barHeight - height) / 2) : 3
    height: row.skyline ? Appearance.barControlHeight : 26

    Repeater {
        id: repeater
        // A count: the items stay while what they show changes with every reading.
        model: row.entries.length

        Rectangle {
            id: entry
            required property int index
            readonly property var modelData: row.entries[index] ?? {key: "", id: "", name: ""}
            readonly property string reorderKey: modelData.key

            objectName: modelData.key.startsWith("left:") ? "monitor-left-" + row.output + "-" + modelData.key : "monitor-control-" + row.output + "-" + (modelData.id || modelData.key)
            Layout.leftMargin: row.glazed ? Islands.lead(row.keys, reorderKey, row.spacing, row.columns) : 0
            Layout.rightMargin: row.glazed ? Islands.trail(row.keys, reorderKey) : 0
            implicitWidth: row.skyline ? Math.ceil(piece.item?.implicitWidth ?? 0) : modelData.label ? Math.max(22, Math.min(66, modelData.label.length * 5 + 10)) : 22
            implicitHeight: row.height
            radius: DesktopStyle.i3 ? 0 : row.skyline ? height / 2 : 5
            color: mouse.containsMouse ? Appearance.hover : "transparent"
            border.width: BarLayout.unlocked ? 1 : 0
            border.color: Theme.alpha(Theme.accent, .35)
            opacity: row.movingKey === modelData.key ? .35 : 1

            Loader {
                id: piece
                anchors.fill: parent
                active: row.skyline
                source: active ? "../modules/bar/BarPreviewPiece.qml" : ""
                onLoaded: item.entry = Qt.binding(() => entry.modelData)
            }
            Text {
                visible: !row.skyline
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
                visible: !row.skyline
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
                objectName: "preview-item-handle-" + row.output + "-" + entry.modelData.key
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point pressPoint
                property bool moving: false
                cursorShape: !BarLayout.unlocked ? Qt.ArrowCursor : moving && pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: event => {
                    row.preview.pointerHeld = true;
                    pressPoint = Qt.point(event.x, event.y);
                    moving = false;
                }
                onPositionChanged: event => {
                    if (!pressed || pressedButtons !== Qt.LeftButton || !BarLayout.unlocked)
                        return;
                    if (!moving && Math.hypot(event.x - pressPoint.x, event.y - pressPoint.y) > 6) {
                        moving = true;
                        row.preview.dragBegin(entry.modelData, mouse, event.x, event.y);
                    }
                    if (moving)
                        row.preview.dragMove(mouse, event.x, event.y);
                }
                onReleased: event => {
                    if (moving) {
                        moving = false;
                        row.preview.dragEnd(mouse, event.x, event.y);
                    } else if (event.button === Qt.RightButton)
                        row.preview.openMenu(entry.modelData, mouse, event.x, event.y);
                    row.preview.pointerHeld = false;
                }
                onCanceled: {
                    row.preview.pointerHeld = false;
                    moving = false;
                    row.preview.dragCancel();
                }
            }
            ControlToolTip {
                visible: mouse.containsMouse && !mouse.pressed
                text: entry.modelData.name || ""
            }
        }
    }
}
