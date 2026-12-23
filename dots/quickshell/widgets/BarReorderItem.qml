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
    // Not part of the order the user edits: it keeps its place and its click.
    property bool fixed: false
    property bool controlDragging: false
    property int dragToken: -1
    function controlPoint(x, y) {
        const p = handle.mapToItem(controlWindow.contentItem, x, y);
        const origin = controlWindow.monitor?.lastIpcObject || {
            x: 0,
            y: 0
        };
        return Qt.point(origin.x + p.x, origin.y + (controlWindow.barOffsetY || 0) + p.y);
    }
    function startControlDrag(x, y) {
        if (!managedControl || !BarLayout.unlocked || controlDragging)
            return;
        const p = controlPoint(x, y);
        ControlCenter.beginDrag(controlId, "bar", controlWindow.screen.name, p.x, p.y);
        controlDragging = ControlCenter.drag?.source === "bar" && ControlCenter.drag.id === controlId;
        dragToken = ControlCenter.drag?.token ?? -1;
    }
    function cancelControlDrag() {
        if (controlDragging && ControlCenter.drag?.token === dragToken)
            ControlCenter.cancelDrag("bar pointer grab cancelled");
        controlDragging = false;
    }
    property bool moved: false
    readonly property bool dragging: handle.drag.active || controlDragging
    // Bound the movement of long labels and offset neighbours so edit mode
    // resembles icon rearrangement without changing layout or pointer targets.
    readonly property bool editingMotion: BarLayout.unlocked && !fixed && visible && !handle.pressed && !controlDragging
    readonly property int motionSeed: Array.from(reorderKey).reduce((sum, ch) => sum + ch.charCodeAt(0), 0)
    readonly property real wiggleAngle: Math.min(2.5, 75 / Math.max(1, width))
    readonly property int wiggleDirection: motionSeed % 2 ? -1 : 1
    signal dropped(string key, real positionX)

    Layout.column: column
    Layout.row: 0
    Layout.alignment: Qt.AlignVCenter
    // Glass and air at the ends of an island of controls, where the bar has them.
    readonly property real trail: reorderSurface.trailFor?.(reorderKey) ?? 0
    Layout.leftMargin: reorderSurface.leadFor?.(reorderKey) ?? 0
    Layout.rightMargin: trail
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
        enabled: (!BarLayout.unlocked || slot.fixed) && !controlDragging
        opacity: controlDragging ? .45 : handle.drag.active ? 0.7 : 1
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.accent, handle.containsMouse ? 0.12 : 0.04)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, handle.containsMouse ? 0.75 : 0.30)
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.deepin?4:height/2)
        opacity: BarLayout.unlocked && !slot.fixed ? 1 : 0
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
        objectName: "bar-edit-handle"
        visible: BarLayout.unlocked && !slot.fixed
        enabled: visible
        acceptedButtons: Qt.LeftButton
        hoverEnabled: BarLayout.unlocked
        // A disabled MouseArea can still contribute a cursor to its window.
        // Remove the edit overlay entirely when locked, including its cursor.
        cursorShape: !BarLayout.unlocked ? Qt.ArrowCursor : pressed && slot.moved ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        // Own the press before it leaves the 24px native bar surface. Passive
        // handlers can miss their threshold when the cursor crosses its edge.
        preventStealing: true
        drag.target: slot.managedControl ? null : visual
        drag.axis: slot.managedControl ? Drag.XAndYAxis : Drag.XAxis
        property point pressPoint
        drag.threshold: 6
        onPressed: event => {
            slot.moved = false;
            pressPoint = Qt.point(event.x, event.y);
        }
        // The pointer leaves the bar while it carries an item.
        onPressedChanged: ControlCenter.touchBar("item", pressed)
        Component.onDestruction: if (pressed)
            ControlCenter.touchBar("item", false)
        onPressAndHold: event => slot.startControlDrag(event.x, event.y)
        onPositionChanged: event => {
            if (!pressed)
                return;
            if (slot.managedControl) {
                if (Math.hypot(event.x - pressPoint.x, event.y - pressPoint.y) >= 6) {
                    slot.moved = true;
                    slot.startControlDrag(event.x, event.y);
                }
                if (slot.controlDragging) {
                    const p = slot.controlPoint(event.x, event.y);
                    ControlCenter.updateDrag(p.x, p.y);
                }
            } else if (drag.active)
                slot.moved = true;
        }
        onReleased: event => {
            if (slot.controlDragging) {
                const p = slot.controlPoint(event.x, event.y);
                slot.controlDragging = false;
                ControlCenter.finishDrag(p.x, p.y);
            } else if (slot.moved) {
                const point = mapToItem(slot.reorderSurface, event.x, event.y);
                slot.dropped(slot.reorderKey, point.x);
            }
            visual.x = 0;
            visual.y = 0;
            slot.moved = false;
        }
        onCanceled: {
            slot.cancelControlDrag();
            visual.x = 0;
            visual.y = 0;
            slot.moved = false;
        }
        onVisibleChanged: if (!visible)
            slot.cancelControlDrag()
        onWheel: event => event.accepted = false
    }
    BarTooltip {
        target: slot
        text: Language.t("Arrastra para cambiar de posición")
        hovered: BarLayout.unlocked && handle.containsMouse && !handle.pressed
    }
}
