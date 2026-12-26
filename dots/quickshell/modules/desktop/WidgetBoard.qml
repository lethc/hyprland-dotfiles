import QtQuick
import "../../core"
import "../../services/DesktopWidgets.js" as Logic

// The widgets of a monitor. The ones that share a side stack up by
// themselves, in a second column when one is full; dragging one changes the order or takes it elsewhere.
Item {
    id: board

    required property var store
    required property var controller
    property string output: ""
    // The ids this monitor shows.
    property var allowed: []
    readonly property var widgets: ({countdowns: countdowns, now: now, today: today, habits: habits, week: week, progress: progress, focus: focusWidget, english: english})
    readonly property var shown: store.widgetOrderOn(output).filter(id => widgets[id].shown)
    readonly property var rows: Logic.fit(shown.map(id => ({id: id, place: store.widgetPlaceOn(id, output), w: widgets[id].width,
        h: widgets[id].naturalHeight, rowHeight: widgets[id].rowHeight, rows: widgets[id].wantedRows, least: widgets[id].leastRows})), width, height)
    readonly property var list: shown.map(id => ({id: id, place: store.widgetPlaceOn(id, output), w: widgets[id].width, h: widgets[id].height}))
    // Where they rest, for the icons to keep clear of; it does not follow a drag.
    readonly property var rests: Logic.stack(list, width, height)

    property string dragged: ""
    property point at: Qt.point(0, 0)
    readonly property var landing: dragged && shown.includes(dragged) ? Logic.drop(list, dragged, at.x, at.y, width, height) : null
    readonly property var spots: landing ? landing.spots : rests
    // The rest make room while one is dragged and settle when it is let go.
    readonly property bool sliding: dragged !== "" || settle.running
    readonly property bool typing: today.typing

    signal menuRequested(string id, real x, real y)

    function stopTyping() { today.stopTyping(); }
    function drag(id, x, y) {
        const widget = widgets[id];
        at = Qt.point(Math.max(0, Math.min(width - widget.width, x)), Math.max(0, Math.min(height - widget.height, y)));
        dragged = id;
    }
    function finish(save) {
        if (!dragged)
            return;
        const result = landing;
        settle.restart();
        if (save && result) {
            // All of them, so that one that follows the countdowns stays put.
            const places = {};
            for (const entry of list)
                places[entry.id] = entry.id === dragged ? result.place : entry.place;
            store.setWidgetPlaces(output, places, result.order.concat(store.widgetOrderOn(output).filter(id => !result.order.includes(id))));
        }
        dragged = "";
    }
    Timer {
        id: settle
        interval: 200
    }

    // Where the dragged one would land.
    Rectangle {
        readonly property var rect: board.landing ? board.spots[board.dragged] : null
        visible: !!rect
        x: rect?.x ?? 0
        y: rect?.y ?? 0
        width: rect?.w ?? 0
        height: rect?.h ?? 0
        radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 6 : 20
        color: Theme.alpha(Theme.accent, .12)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, .7)
    }
    CountdownWidget {
        id: countdowns
        objectName: "desktop-countdowns"
        board: board
    }
    TodayWidget {
        id: today
        objectName: "desktop-today"
        board: board
    }
    NowWidget {
        id: now
        objectName: "desktop-now"
        board: board
    }
    WeekWidget {
        id: week
        objectName: "desktop-week"
        board: board
    }
    ProgressWidget {
        id: progress
        objectName: "desktop-progress"
        board: board
    }
    FocusWidget {
        id: focusWidget
        objectName: "desktop-focus"
        board: board
    }
    EnglishWidget {
        id: english
        objectName: "desktop-english"
        board: board
    }
    HabitsWidget {
        id: habits
        objectName: "desktop-habits"
        board: board
    }
}
