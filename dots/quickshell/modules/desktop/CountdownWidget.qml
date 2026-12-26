import QtQuick
import "countdowns"

// TickTick's countdowns over the wallpaper. The wheel turns the styles that
// show one at a time.
DesktopWidget {
    id: widget

    widgetId: "countdowns"
    readonly property var items: board.store.visibleCountdowns
    property int turn: 0
    readonly property int current: Math.min(turn, Math.max(0, items.length - 1))
    ready: items.length > 0
    width: view.implicitWidth
    height: view.implicitHeight
    onTurned: steps => {
        const count = items.length;
        if (view.turns && count > 1)
            turn = ((current + steps) % count + count) % count;
    }

    CountdownView {
        id: view
        objectName: "countdown-view"
        look: widget.board.store.countdownStyle
        items: widget.items
        current: widget.current
        unit: widget.unit
    }
    // The nearest one is the news again after a day changes the list.
    onItemsChanged: if (items.length && items[0].id !== first) {
        first = items[0].id;
        turn = 0;
    }
    property string first: ""
}
