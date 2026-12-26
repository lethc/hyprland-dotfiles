import QtQuick
import "../../services/Countdowns.js" as Countdowns

// What the widgets share: their place in the board, dragging, the
// menu and the double click. Their content goes over the mouse area, so its
// own buttons come first.
Item {
    id: widget

    required property var board
    required property string widgetId
    // Whether there is something to show.
    property bool ready: true
    readonly property bool shown: ready && board.allowed.includes(widgetId)
    readonly property real unit: Countdowns.SIZES[board.store.widgetSize]
    // Lists give the height of a row and how many they would like; the board
    // says how many fit. The others have a fixed height.
    property real rowHeight: 0
    property int wantedRows: 0
    // With fewer rows than this it goes to another column.
    property int leastRows: 1
    // What the double click does.
    property var opens: () => board.store.openTickTick()
    property real naturalHeight: height
    readonly property int rows: board.rows[widgetId] ?? wantedRows
    readonly property bool dragging: board.dragged === widgetId
    readonly property var spot: board.spots[widgetId] ?? null
    default property alias content: holder.data

    // Wheel steps, down is positive.
    signal turned(int steps)
    // A click on what has no buttons of its own, which may also be dragged.
    signal tapped(real x, real y)

    visible: shown
    x: dragging ? board.at.x : spot?.x ?? 0
    y: dragging ? board.at.y : spot?.y ?? 0
    z: dragging ? 1 : 0
    opacity: dragging ? .85 : 1
    Behavior on x {
        enabled: widget.board.sliding && !widget.dragging
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: widget.board.sliding && !widget.dragging
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: widget.dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property point grab: Qt.point(0, 0)
        property bool held: false
        property real wheelRest: 0
        onPressed: event => {
            widget.board.controller.widgetPressed();
            grab = Qt.point(event.x, event.y);
            held = event.button === Qt.LeftButton;
        }
        onPositionChanged: event => {
            if (!held)
                return;
            const p = mapToItem(widget.board, event.x, event.y);
            if (!widget.dragging && Math.hypot(p.x - grab.x - widget.x, p.y - grab.y - widget.y) <= 6)
                return;
            widget.board.drag(widget.widgetId, p.x - grab.x, p.y - grab.y);
        }
        onReleased: event => {
            if (event.button === Qt.RightButton) {
                // Like the icons' menu, on release so the pointer grab has ended.
                const p = mapToItem(widget.board, event.x, event.y);
                widget.board.menuRequested(widget.widgetId, p.x, p.y);
                return;
            }
            if (held && !widget.dragging)
                widget.tapped(event.x, event.y);
            held = false;
            widget.board.finish(true);
            widget.board.controller.interacted();
        }
        onCanceled: {
            held = false;
            widget.board.finish(false);
        }
        onDoubleClicked: event => {
            if (event.button === Qt.LeftButton)
                widget.opens();
        }
        onWheel: event => {
            wheelRest += event.angleDelta.y;
            const steps = Math.trunc(wheelRest / 120);
            wheelRest -= steps * 120;
            if (steps)
                widget.turned(-steps);
        }
    }
    Item {
        id: holder
        anchors.fill: parent
    }
}
