pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../core"

Item {
    id: slot
    required property string reorderKey
    required property int column
    required property Item reorderSurface
    required property Item control
    readonly property string controlId: reorderKey.startsWith("cc:") ? reorderKey.slice(3) : reorderKey
    readonly property bool managedControl: !!controlWindow && ControlCenter.managed(reorderKey)
    readonly property var controlWindow: reorderSurface.barWindow || null
    function controlPoint() {
        const p = slot.mapToItem(controlWindow.contentItem, ctrlDrag.centroid.position.x, ctrlDrag.centroid.position.y);
        const origin = controlWindow.monitor?.lastIpcObject || {
            x: 0,
            y: 0
        };
        return Qt.point(origin.x + p.x, origin.y + p.y);
    }
    DragHandler {
        id: ctrlDrag
        enabled: slot.managedControl
        target: null
        cursorShape: Qt.ClosedHandCursor
        // Compositor state covers unfocused Wayland bars; Qt modifiers also
        // work when this client already has keyboard focus.
        acceptedModifiers: ControlCenter.controlHeld ? Qt.KeyboardModifierMask : Qt.ControlModifier
        acceptedButtons: Qt.LeftButton
        dragThreshold: 6
        onActiveChanged: {
            if (active) {
                const p = slot.controlPoint();
                ControlCenter.beginDrag(slot.controlId, "bar", slot.controlWindow.screen.name, p.x, p.y);
            } else if (ControlCenter.drag?.id === slot.controlId) {
                const p = slot.controlPoint();
                ControlCenter.finishDrag(p.x, p.y);
            }
        }
        onCentroidChanged: if (active) {
            const p = slot.controlPoint();
            ControlCenter.updateDrag(p.x, p.y);
        }
        onCanceled: ControlCenter.cancelDrag()
    }
    property bool moved: false
    readonly property bool dragging: handle.drag.active
    // Bound the movement of long labels and offset neighbours so edit mode
    // resembles icon rearrangement without changing layout or pointer targets.
    readonly property bool editingMotion: BarLayout.unlocked && visible && !handle.pressed
    readonly property int motionSeed: Array.from(reorderKey).reduce((sum, ch) => sum + ch.charCodeAt(0), 0)
    readonly property real wiggleAngle: Math.min(2.5, 75 / Math.max(1, width))
    readonly property int wiggleDirection: motionSeed % 2 ? -1 : 1
    signal dropped(string key, real positionX)

    Layout.column: column
    Layout.row: 0
    Layout.alignment: Qt.AlignVCenter
    implicitWidth: control ? Math.max(control.implicitWidth, control.width) : 0
    implicitHeight: Appearance.barControlHeight
    z: dragging ? 10 : 0
    Component.onCompleted: control.parent = visual

    Item {
        id: visual
        property real editRotation: 0
        rotation: slot.editingMotion ? editRotation : 0
        transformOrigin: Item.Center
        SequentialAnimation on editRotation {
            running: slot.editingMotion
            loops: Animation.Infinite
            NumberAnimation {
                to: slot.wiggleDirection * slot.wiggleAngle
                duration: 150 + slot.motionSeed % 45
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: -slot.wiggleDirection * slot.wiggleAngle
                duration: 150 + slot.motionSeed % 45
                easing.type: Easing.InOutSine
            }
        }
        width: slot.width
        height: slot.height
        enabled: !BarLayout.unlocked && !ctrlDrag.active
        opacity: handle.drag.active ? 0.7 : 1
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.accent, handle.containsMouse ? 0.12 : 0.04)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, handle.containsMouse ? 0.75 : 0.30)
        radius: 4
        opacity: BarLayout.unlocked ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }
        }
    }
    MouseArea {
        id: handle
        anchors.fill: parent
        visible: BarLayout.unlocked && !(slot.managedControl && ControlCenter.controlHeld)
        enabled: visible
        acceptedButtons: Qt.LeftButton
        hoverEnabled: BarLayout.unlocked
        // A disabled MouseArea can still contribute a cursor to its window.
        // Remove the edit overlay entirely when locked, including its cursor.
        cursorShape: !BarLayout.unlocked ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: visual
        drag.axis: Drag.XAxis
        drag.threshold: 6
        onPressed: event => {
            if (slot.managedControl && (event.modifiers & Qt.ControlModifier)) {
                event.accepted = false;
                return;
            }
            slot.moved = false;
        }
        onPositionChanged: if (drag.active)
            slot.moved = true
        onReleased: event => {
            const point = mapToItem(slot.reorderSurface, event.x, event.y);
            visual.x = 0;
            visual.y = 0;
            if (slot.moved)
                slot.dropped(slot.reorderKey, point.x);
        }
        onCanceled: {
            visual.x = 0;
            visual.y = 0;
            slot.moved = false;
        }
        onWheel: event => event.accepted = false
    }
    BarTooltip {
        target: slot
        text: Language.t("Arrastra para cambiar de posición")
        hovered: BarLayout.unlocked && handle.containsMouse && !handle.pressed
    }
}
