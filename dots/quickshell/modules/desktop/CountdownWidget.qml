import QtQuick
import "../../services/Countdowns.js" as Countdowns
import "countdowns"

// TickTick's countdowns over the wallpaper. Drag it to move it, double-click
// opens TickTick and the wheel turns the styles that show one at a time.
Item {
    id: widget

    required property var store
    required property var controller
    required property real areaWidth
    required property real areaHeight
    readonly property var items: store.visibleCountdowns
    // Whether this monitor shows it, and the monitor's name for its place.
    property bool allowed: true
    property string output: ""
    readonly property var place: store.countdownPositionOn(output)
    readonly property bool shown: allowed && store.countdownEnabled && items.length > 0
    property int turn: 0
    readonly property int current: Math.min(turn, Math.max(0, items.length - 1))
    property bool dragging: false
    property point dragged: Qt.point(0, 0)
    readonly property real restX: Countdowns.place(place[0], width, areaWidth)
    readonly property real restY: Countdowns.place(place[1], height, areaHeight)
    // Where it rests, for the icons to keep clear of; it does not follow a drag.
    readonly property var rest: shown ? {x: restX, y: restY, w: width, h: height} : null

    signal menuRequested(real x, real y)

    visible: shown
    width: view.implicitWidth
    height: view.implicitHeight
    x: dragging ? dragged.x : restX
    y: dragging ? dragged.y : restY
    opacity: dragging ? .85 : 1

    CountdownView {
        id: view
        objectName: "countdown-view"
        look: widget.store.countdownStyle
        items: widget.items
        current: widget.current
        unit: Countdowns.SIZES[widget.store.countdownSize]
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: widget.dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property point grab: Qt.point(0, 0)
        property bool held: false
        property real wheelRest: 0
        function finish(save) {
            if (widget.dragging && save)
                widget.store.setCountdownPosition(Countdowns.shareOf(widget.x, widget.width, widget.areaWidth),
                                                  Countdowns.shareOf(widget.y, widget.height, widget.areaHeight), widget.output);
            widget.dragging = false;
            held = false;
        }
        onPressed: event => {
            widget.controller.widgetPressed();
            grab = Qt.point(event.x, event.y);
            held = event.button === Qt.LeftButton;
        }
        onPositionChanged: event => {
            if (!held)
                return;
            const p = mapToItem(widget.parent, event.x, event.y);
            if (!widget.dragging && Math.hypot(p.x - grab.x - widget.x, p.y - grab.y - widget.y) <= 6)
                return;
            widget.dragged = Qt.point(Math.max(0, Math.min(widget.areaWidth - widget.width, p.x - grab.x)),
                                      Math.max(0, Math.min(widget.areaHeight - widget.height, p.y - grab.y)));
            widget.dragging = true;
        }
        onReleased: event => {
            if (event.button === Qt.RightButton) {
                // Like the icons' menu, on release so the pointer grab has ended.
                const p = mapToItem(widget.parent, event.x, event.y);
                widget.menuRequested(p.x, p.y);
                return;
            }
            finish(true);
            widget.controller.interacted();
        }
        onCanceled: finish(false)
        onDoubleClicked: event => {
            if (event.button === Qt.LeftButton)
                widget.store.openTickTick();
        }
        onWheel: event => {
            if (!view.turns || widget.items.length < 2)
                return;
            wheelRest += event.angleDelta.y;
            const steps = Math.trunc(wheelRest / 120);
            wheelRest -= steps * 120;
            const count = widget.items.length;
            widget.turn = ((widget.current - steps) % count + count) % count;
        }
    }
    // The nearest one is the news again after a day changes the list.
    onItemsChanged: if (items.length && items[0].id !== first) {
        first = items[0].id;
        turn = 0;
    }
    property string first: ""
}
