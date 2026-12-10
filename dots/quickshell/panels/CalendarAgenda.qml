pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../modules/tasks"
import "../modules/tasks/TaskTime.js" as TaskTime

// One day's TickTick tasks inside the calendar: complete them, or add one for
// that date. It also lists the day's habits to check in, what was finished
// that day and, today, what is overdue.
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
    function add() {
        const title = titleField.text.trim();
        const time = TaskTime.parse(timeField.text);
        timeField.invalid = time === null;
        if (!title || time === null)
            return;
        store.mutate("create", {title: title, date: Qt.formatDate(day, "yyyy-MM-dd"), time: time});
        titleField.text = "";
        timeField.text = "";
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
        y: title.height + 8
        width: parent.width
        height: addRow.y - y - 8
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
                    detail: agenda.progress(modelData)
                    future: agenda.future
                    onToggled: agenda.check(modelData)
                }
            }
            Text {
                visible: agenda.overdue.length > 0
                topPadding: 6
                text: Language.tr("Atrasadas · ", "Overdue · ") + agenda.overdue.length
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                font.bold: true
            }
            Repeater {
                model: agenda.overdue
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
    Row {
        id: addRow
        y: parent.height - height
        width: parent.width
        spacing: 6
        TaskField {
            id: titleField
            objectName: "agenda-new-title"
            width: parent.width - timeField.width - parent.spacing
            pixelSize: 12
            placeholder: Language.tr("Nueva tarea para el ", "New task for ") + agenda.day.toLocaleDateString(agenda.locale, "d MMM")
            nextItem: timeField.input
            onAccepted: agenda.add()
        }
        TaskField {
            id: timeField
            objectName: "agenda-new-time"
            width: 66
            pixelSize: 12
            placeholder: Language.tr("Hora", "Time")
            previousItem: titleField.input
            onAccepted: agenda.add()
        }
    }

    component TaskLine: Rectangle {
        id: line
        required property var modelData
        required property int index
        property bool late: false
        property bool finished: false
        readonly property color tint: modelData.priority === 5 ? Theme.red : modelData.priority === 3 ? Theme.orange : modelData.priority === 1 ? Theme.blue : Theme.muted
        objectName: (late ? "agenda-overdue-" : finished ? "agenda-done-" : "agenda-task-") + index
        width: lines.width
        height: 40
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 10)
        color: Appearance.control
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
            activeFocusOnTab: !line.finished
            Accessible.role: Accessible.Button
            Accessible.name: Language.tr("Completar ", "Complete ") + line.modelData.title
            Keys.onSpacePressed: check.complete()
            Keys.onReturnPressed: check.complete()
            function complete() {
                agenda.store.mutate("complete", {id: line.modelData.id, projectId: line.modelData.projectId});
            }
            Text {
                anchors.centerIn: parent
                visible: line.finished || checkMouse.containsMouse || check.activeFocus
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
                onClicked: check.complete()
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
                text: line.finished ? Language.tr("Completada ", "Completed ") + line.modelData.time + (line.modelData.projectName ? " · " + line.modelData.projectName : "") : line.late ? agenda.lateSince(line.modelData) + " · " + agenda.when(line.modelData) : agenda.when(line.modelData)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
            }
        }
    }
}
