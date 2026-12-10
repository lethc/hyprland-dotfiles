pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// One day's TickTick tasks inside the calendar, to complete, edit or delete. It
// also lists the day's habits to check in, what was finished that day and,
// today, what is overdue. The editing itself is CalendarTaskSheet's.
Item {
    id: agenda

    required property var store
    property date day: new Date()
    property var tasks: []
    property var overdue: []
    property var done: []
    property var habits: []
    // Days after today cannot be checked in.
    property bool future: false
    property string heading: ""
    property var locale: Qt.locale()

    function when(task) {
        const clock = task.allDay ? Language.tr("Todo el día", "All day") : task.time + (task.until ? "–" + task.until : "");
        return clock + (task.projectName ? " · " + task.projectName : "");
    }
    function lateSince(task) {
        const parts = task.date.split("-").map(Number);
        return new Date(parts[0], parts[1] - 1, parts[2], 12).toLocaleDateString(agenda.locale, "d MMM");
    }
    // A click adds one step towards the goal; on a reached goal it clears it.
    function check(habit) {
        if (future)
            return;
        const value = habit.done ? 0 : habit.numeric ? Math.min(habit.goal, habit.value + habit.step) : habit.goal;
        store.mutate("checkin", {habitId: habit.id, date: Qt.formatDate(day, "yyyy-MM-dd"), value: value, goal: habit.goal});
    }
    function progress(habit) {
        const parts = [];
        if (habit.numeric)
            parts.push(habit.value + " / " + habit.goal + " " + (habit.unit === "Count" ? Language.tr("veces", "times") : habit.unit));
        if (habit.streak)
            parts.push(Language.tr("Racha de " + habit.streak + (habit.streak === 1 ? " día" : " días"), habit.streak + (habit.streak === 1 ? " day" : " days") + " in a row"));
        parts.push(Language.tr(habit.total + (habit.total === 1 ? " vez en total" : " veces en total"), habit.total + " in total"));
        return parts.join(" · ");
    }
    // Overdue tasks stay folded into one line until asked for.
    property bool overdueOpen: false
    // Arrow keys walk the day's rows: tasks, habits, the overdue line and,
    // unfolded, its tasks. Tab and Shift+Tab hand focus back to the host.
    property int cursor: 0
    readonly property bool listFocused: keys.activeFocus
    readonly property int overdueSlot: tasks.length + habits.length
    readonly property int rows: overdueSlot + (overdue.length ? 1 + (overdueOpen ? overdue.length : 0) : 0)
    onRowsChanged: cursor = Math.max(0, Math.min(cursor, rows - 1))
    signal tabbed
    signal backtabbed
    signal editRequested(var task, bool byKeyboard)
    // The task Delete has been pressed on once.
    property string armedId: ""
    onCursorChanged: armedId = ""
    onListFocusedChanged: if (!listFocused) armedId = ""

    function focusList(at) {
        if (!rows)
            return false;
        cursor = Math.max(0, Math.min(rows - 1, at || 0));
        if (!cursor)
            flick.contentY = 0;
        keys.forceActiveFocus();
        return true;
    }
    function taskAt(slot) {
        return slot < tasks.length ? tasks[slot] : slot > overdueSlot ? overdue[slot - overdueSlot - 1] : null;
    }
    function reveal(item) {
        if (!listFocused)
            return;
        const top = item.mapToItem(lines, 0, 0).y;
        if (top < flick.contentY)
            flick.contentY = top;
        else if (top + item.height > flick.contentY + flick.height)
            flick.contentY = top + item.height - flick.height;
    }
    function activate() {
        if (cursor < tasks.length)
            complete(tasks[cursor]);
        else if (cursor < overdueSlot)
            check(habits[cursor - tasks.length]);
        else if (cursor === overdueSlot)
            overdueOpen = !overdueOpen;
        else
            complete(overdue[cursor - overdueSlot - 1]);
    }
    function complete(task) {
        store.mutate("complete", {id: task.id, projectId: task.projectId});
    }
    // A key held down must not run through the list completing tasks.
    function keyPressed(event) {
        if (event.key === Qt.Key_Down)
            cursor = Math.min(rows - 1, cursor + 1);
        else if (event.key === Qt.Key_Up)
            cursor = Math.max(0, cursor - 1);
        else if (event.key === Qt.Key_Home)
            cursor = 0;
        else if (event.key === Qt.Key_End)
            cursor = rows - 1;
        else if (event.key === Qt.Key_Space && !event.isAutoRepeat)
            activate();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!event.isAutoRepeat && taskAt(cursor))
                editRequested(taskAt(cursor), true);
            else if (!event.isAutoRepeat && cursor === overdueSlot)
                activate();
        } else if (event.key === Qt.Key_Delete) {
            const task = taskAt(cursor);
            if (task && !event.isAutoRepeat) {
                if (armedId === task.id)
                    store.mutate("delete", {id: task.id, projectId: task.projectId});
                armedId = armedId === task.id ? "" : task.id;
            }
        }
        else if (event.key === Qt.Key_Tab)
            tabbed();
        else if (event.key === Qt.Key_Backtab)
            backtabbed();
        else
            return;
        event.accepted = true;
    }

    Item {
        id: keys
        Keys.onPressed: event => agenda.keyPressed(event)
    }
    Text {
        id: title
        width: parent.width
        text: agenda.heading
        elide: Text.ElideRight
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 13
        font.bold: true
    }
    Flickable {
        id: flick
        y: title.height + 8
        width: parent.width
        height: parent.height - y
        contentHeight: lines.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: lines
            width: parent.width
            spacing: 5
            Repeater {
                model: agenda.tasks
                TaskLine {}
            }
            Text {
                visible: !agenda.tasks.length && !agenda.done.length
                text: Language.tr("Sin tareas este día", "No tasks on this day")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            Text {
                visible: agenda.habits.length > 0
                topPadding: 6
                text: Language.tr("Hábitos · ", "Habits · ") + agenda.habits.filter(habit => habit.done).length + "/" + agenda.habits.length
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                font.bold: true
            }
            Repeater {
                model: agenda.habits
                CalendarHabit {
                    required property var modelData
                    required property int index
                    objectName: "agenda-habit-" + index
                    width: lines.width
                    habit: modelData
                    highlighted: agenda.listFocused && agenda.cursor === agenda.tasks.length + index
                    onHighlightedChanged: if (highlighted) agenda.reveal(this)
                    detail: agenda.progress(modelData)
                    future: agenda.future
                    onToggled: agenda.check(modelData)
                }
            }
            Rectangle {
                id: overdueLine
                objectName: "agenda-overdue-toggle"
                readonly property bool highlighted: agenda.listFocused && agenda.cursor === agenda.overdueSlot
                onHighlightedChanged: if (highlighted) agenda.reveal(this)
                visible: agenda.overdue.length > 0
                width: parent.width
                height: 28
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 8)
                color: overdueMouse.containsMouse ? Appearance.hover : "transparent"
                border.width: highlighted ? 2 : 0
                border.color: Theme.text
                Accessible.role: Accessible.Button
                Accessible.name: overdueText.text
                Row {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text {
                        id: overdueText
                        anchors.verticalCenter: parent.verticalCenter
                        text: Language.tr("Atrasadas · ", "Overdue · ") + agenda.overdue.length
                        color: Theme.red
                        font.family: Appearance.uiFont
                        font.pixelSize: 11
                        font.bold: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: agenda.overdueOpen ? "expand_less" : "expand_more"
                        color: Theme.red
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                    }
                }
                MouseArea {
                    id: overdueMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: agenda.overdueOpen = !agenda.overdueOpen
                }
            }
            Repeater {
                model: agenda.overdueOpen ? agenda.overdue : []
                TaskLine {
                    late: true
                }
            }
            Text {
                visible: agenda.done.length > 0
                topPadding: 6
                text: Language.tr("Completadas · ", "Completed · ") + agenda.done.length
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                font.bold: true
            }
            Repeater {
                model: agenda.done
                TaskLine {
                    finished: true
                }
            }
        }
    }
    component TaskLine: Rectangle {
        id: line
        required property var modelData
        required property int index
        property bool late: false
        property bool finished: false
        readonly property int slot: finished ? -1 : late ? agenda.overdueSlot + 1 + index : index
        readonly property bool highlighted: agenda.listFocused && agenda.cursor === slot
        onHighlightedChanged: if (highlighted) agenda.reveal(this)
        readonly property bool armed: !finished && agenda.armedId === modelData.id
        border.width: highlighted || armed ? 2 : 0
        border.color: armed ? Theme.red : Theme.text
        readonly property color tint: modelData.priority === 5 ? Theme.red : modelData.priority === 3 ? Theme.orange : modelData.priority === 1 ? Theme.blue : Theme.muted
        objectName: (late ? "agenda-overdue-" : finished ? "agenda-done-" : "agenda-task-") + index
        width: lines.width
        height: 40
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 10)
        color: !finished && rowMouse.containsMouse ? Appearance.hover : Appearance.control
        // Under the check circle, so that one keeps its own click.
        MouseArea {
            id: rowMouse
            anchors.fill: parent
            enabled: !line.finished
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: agenda.editRequested(line.modelData, false)
        }
        Rectangle {
            id: check
            objectName: "agenda-complete"
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: DesktopStyle.i3 ? 0 : 9
            color: line.finished ? Theme.alpha(Theme.muted, .35) : checkMouse.containsMouse ? Theme.alpha(line.tint, .25) : "transparent"
            border.width: line.finished ? 0 : 2
            border.color: line.tint
            enabled: !line.finished
            Accessible.role: Accessible.Button
            Accessible.name: Language.tr("Completar ", "Complete ") + line.modelData.title
            Text {
                anchors.centerIn: parent
                visible: line.finished || checkMouse.containsMouse
                text: "check"
                color: Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 12
            }
            MouseArea {
                id: checkMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: agenda.complete(line.modelData)
            }
        }
        Column {
            x: 38
            width: parent.width - x - 10
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                text: line.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: line.finished ? Theme.muted : Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
                font.strikeout: line.finished
            }
            Text {
                width: parent.width
                text: line.armed ? Language.tr("Pulsa Supr otra vez para borrar", "Press Del again to delete") : line.finished ? Language.tr("Completada ", "Completed ") + line.modelData.time + (line.modelData.projectName ? " · " + line.modelData.projectName : "") : line.late ? agenda.lateSince(line.modelData) + " · " + agenda.when(line.modelData) : agenda.when(line.modelData)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: line.armed ? Theme.red : Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
            }
        }
    }
}
