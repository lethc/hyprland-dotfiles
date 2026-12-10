pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../modules/tasks"
import "../modules/tasks/TaskTime.js" as TaskTime

// One day's TickTick tasks inside the calendar: complete them, or add one for
// that date. Today also lists what is overdue.
Item {
    id: agenda

    required property var store
    property date day: new Date()
    property var tasks: []
    property var overdue: []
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
                visible: !agenda.tasks.length
                text: Language.tr("Sin tareas este día", "No tasks on this day")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 12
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
        readonly property color tint: modelData.priority === 5 ? Theme.red : modelData.priority === 3 ? Theme.orange : modelData.priority === 1 ? Theme.blue : Theme.muted
        objectName: (late ? "agenda-overdue-" : "agenda-task-") + index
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
            color: checkMouse.containsMouse ? Theme.alpha(line.tint, .25) : "transparent"
            border.width: 2
            border.color: line.tint
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: Language.tr("Completar ", "Complete ") + line.modelData.title
            Keys.onSpacePressed: check.complete()
            Keys.onReturnPressed: check.complete()
            function complete() {
                agenda.store.mutate("complete", {id: line.modelData.id, projectId: line.modelData.projectId});
            }
            Text {
                anchors.centerIn: parent
                visible: checkMouse.containsMouse || check.activeFocus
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
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            Text {
                width: parent.width
                text: line.late ? agenda.lateSince(line.modelData) + " · " + agenda.when(line.modelData) : agenda.when(line.modelData)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
            }
        }
    }
}
