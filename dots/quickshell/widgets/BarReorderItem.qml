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
    property bool moved: false
    readonly property bool dragging: handle.drag.active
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
        width: slot.width
        height: slot.height
        enabled: !BarLayout.unlocked
        opacity: handle.drag.active ? 0.7 : 1
    }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Appearance.hairline
        radius: 4
        visible: BarLayout.unlocked && handle.containsMouse
    }
    MouseArea {
        id: handle
        anchors.fill: parent
        visible: BarLayout.unlocked
        enabled: BarLayout.unlocked
        acceptedButtons: Qt.LeftButton
        hoverEnabled: BarLayout.unlocked
        // A disabled MouseArea can still contribute a cursor to its window.
        // Remove the edit overlay entirely when locked, including its cursor.
        cursorShape: !BarLayout.unlocked ? Qt.ArrowCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: visual
        drag.axis: Drag.XAxis
        drag.threshold: 6
        onPressed: slot.moved = false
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
