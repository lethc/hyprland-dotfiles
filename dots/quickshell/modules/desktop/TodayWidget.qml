pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../services/DesktopWidgets.js" as Logic
import "countdowns"

// Today's TickTick tasks, the overdue ones first and the finished ones last.
// The circle completes a task and the last line adds one for today.
DesktopWidget {
    id: widget

    widgetId: "today"
    readonly property var store: board.store
    readonly property var pending: store.tasks || []
    readonly property var entries: pending.map(task => ({task: task, state: "open"}))
        .concat(store.addingTasks.map(title => ({task: {title: title, priority: 0, allDay: true, time: "", date: "", overdue: false}, state: "adding"})),
                store.doneTasks.map(task => ({task: task, state: "done"})))
    readonly property int total: entries.length
    property int offset: 0
    readonly property int start: Math.max(0, Math.min(offset, total - rows))
    readonly property bool typing: field.activeFocus
    readonly property real chrome: header.height + 42 * unit + (failure.visible ? failure.height : 0)

    ready: store.tasks !== null
    rowHeight: 32 * unit
    wantedRows: Math.max(1, Math.min(7, total))
    leastRows: 3
    naturalHeight: Math.round(chrome + wantedRows * rowHeight)
    width: Math.round(284 * unit)
    height: Math.round(chrome + rows * rowHeight)
    onTurned: steps => offset = Math.max(0, Math.min(total - rows, start + steps))

    function tint(task) {
        return task.priority === 5 ? Theme.red : task.priority === 3 ? Theme.orange : task.priority === 1 ? Theme.blue : Theme.muted;
    }
    function stopTyping() { field.focus = false; }
    function submit() {
        const title = field.text.trim();
        if (!title)
            return;
        field.clear();
        store.taskAdded(title);
    }
    Connections {
        target: widget.store
        function onTaskReturned(title) {
            if (!field.text && widget.board.output === widget.store.activeOutput)
                field.text = title;
        }
    }

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    WidgetHeader {
        id: header
        width: parent.width
        unit: widget.unit
        title: Language.tr("Hoy", "Today")
        count: Logic.counter(widget.store.doneTasks.length, widget.total, Language)
        complete: widget.total > 0 && widget.store.doneTasks.length === widget.total
        hiddenRows: Math.max(0, widget.total - widget.rows)
    }
    CountdownLabel {
        objectName: "today-empty"
        visible: widget.total === 0
        x: 16 * widget.unit
        y: header.height
        height: widget.rowHeight
        width: parent.width - 2 * x
        verticalAlignment: Text.AlignVCenter
        text: Language.tr("Nada para hoy", "Nothing for today")
        color: Theme.muted
        font.pixelSize: 13 * widget.unit
    }
    Column {
        id: list
        y: header.height
        width: parent.width
        Repeater {
            model: widget.entries.slice(widget.start, widget.start + widget.rows)
            Item {
                id: row
                required property var modelData
                readonly property var task: modelData.task
                readonly property bool finished: modelData.state === "done"
                objectName: "today-row"
                width: list.width
                height: widget.rowHeight
                opacity: modelData.state === "adding" ? .5 : 1
                HoverHandler {
                    id: over
                    enabled: row.modelData.state === "open"
                }
                Rectangle {
                    id: circle
                    x: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18 * widget.unit
                    height: width
                    radius: width / 2
                    color: row.finished ? Theme.alpha(Theme.accent, .9) : press.containsMouse ? Theme.alpha(widget.tint(row.task), .25) : "transparent"
                    border.width: row.finished ? 0 : 1.6 * widget.unit
                    border.color: widget.tint(row.task)
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: row.task.title
                    Accessible.checked: row.finished
                    Text {
                        anchors.centerIn: parent
                        visible: row.finished || press.containsMouse
                        text: "check"
                        color: row.finished ? Theme.onAccent : Theme.text
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 13 * widget.unit
                    }
                    MouseArea {
                        id: press
                        objectName: "today-complete"
                        anchors.fill: parent
                        anchors.margins: -6 * widget.unit
                        enabled: row.modelData.state === "open"
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widget.store.taskCompleted(row.task)
                    }
                }
                CountdownLabel {
                    x: 44 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: when.x - x - 8 * widget.unit
                    text: row.task.title
                    color: row.finished ? Theme.muted : Theme.text
                    font.pixelSize: 13 * widget.unit
                    font.strikeout: row.finished
                }
                // Starts a focus session with this task, instead of its time.
                WidgetButton {
                    objectName: "today-focus"
                    visible: over.hovered && widget.store.widgetEnabled("focus") && !!widget.store.focus
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    unit: widget.unit
                    symbol: "play_arrow"
                    label: Language.tr("Enfocarse en esta tarea", "Focus on this task")
                    onClicked: widget.store.focus.begin(row.task)
                }
                CountdownLabel {
                    id: when
                    opacity: over.hovered && widget.store.widgetEnabled("focus") && !!widget.store.focus ? 0 : 1
                    anchors.right: parent.right
                    anchors.rightMargin: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.finished ? "" : Logic.taskTime(row.task, Language)
                    color: row.task.overdue ? Theme.red : Theme.muted
                    font.pixelSize: 11 * widget.unit
                }
            }
        }
    }
    CountdownLabel {
        id: failure
        objectName: "today-error"
        visible: widget.store.taskError !== ""
        x: 16 * widget.unit
        y: header.height + widget.rows * widget.rowHeight
        width: parent.width - 2 * x
        height: 20 * widget.unit
        verticalAlignment: Text.AlignVCenter
        text: widget.store.taskError
        color: Theme.red
        font.pixelSize: 11 * widget.unit
    }
    Text {
        x: 15 * widget.unit
        anchors.verticalCenter: field.verticalCenter
        text: "add"
        color: field.activeFocus ? Theme.accent : Theme.muted
        font.family: "Material Symbols Rounded"
        font.pixelSize: 20 * widget.unit
    }
    TextField {
        id: field
        objectName: "today-add"
        x: 40 * widget.unit
        width: parent.width - x - 12 * widget.unit
        height: 34 * widget.unit
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6 * widget.unit
        padding: 4
        maximumLength: 512
        placeholderText: Language.tr("Añadir tarea para hoy", "Add a task for today")
        placeholderTextColor: Theme.muted
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.onAccent
        font.family: Appearance.uiFont
        font.pixelSize: 13 * widget.unit
        verticalAlignment: TextInput.AlignVCenter
        background: Item {
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: field.activeFocus ? Theme.accent : "transparent"
            }
        }
        Accessible.name: placeholderText
        // The desktop only takes the keyboard when it is asked for.
        onPressed: {
            widget.board.controller.widgetPressed();
            field.forceActiveFocus();
        }
        onReleased: widget.board.controller.interacted()
        onAccepted: widget.submit()
        Keys.onEscapePressed: {
            field.clear();
            widget.board.controller.takeFocus();
        }
    }
}
