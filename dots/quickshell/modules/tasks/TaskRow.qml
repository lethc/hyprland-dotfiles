pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../widgets"
import "TaskTime.js" as TaskTime

// One task: checkbox, title and schedule. Clicking the row opens an inline
// editor; deleting needs a second click, like the power menu.
Rectangle {
    id: row
    required property var task
    required property var store
    property bool editing: false
    property bool armedDelete: false
    property bool remindersOpen: false
    property bool keyboardCurrent: false
    property bool deleteArmed: false
    signal editRequested(string id)
    signal closeRequested

    readonly property color priorityColor: task.priority === 5 ? Theme.red : task.priority === 3 ? Theme.orange : task.priority === 1 ? Theme.blue : Appearance.hairline
    readonly property string schedule: {
        if (task.allDay)
            return task.overdue ? new Date(task.date + "T12:00:00").toLocaleDateString(Language.locale, "d MMM") : Language.tr("Todo el día", "All day");
        const range = task.time + (task.until ? "–" + task.until : "");
        return task.overdue ? new Date(task.date + "T12:00:00").toLocaleDateString(Language.locale, "d MMM") + " · " + range : range;
    }

    function save() {
        const title = titleField.text.trim();
        titleField.invalid = !title;
        const time = TaskTime.parse(timeField.text);
        timeField.invalid = time === null;
        dateField.invalid = !/^\d{4}-\d{2}-\d{2}$/.test(dateField.text.trim());
        if (titleField.invalid || timeField.invalid || dateField.invalid)
            return;
        const payload = {id: task.id, projectId: task.projectId};
        if (title !== task.title) payload.title = title;
        if (notesField.text !== task.content) payload.content = notesField.text;
        if (priorityPicker.value !== task.priority) payload.priority = priorityPicker.value;
        if (dateField.text.trim() !== task.date) payload.date = dateField.text.trim();
        if (time !== task.time) payload.time = time;
        const sorted = list => JSON.stringify(list.slice().sort((a, b) => a - b));
        if (sorted(reminderPicker.offsets) !== sorted(task.reminders || [])) payload.reminders = reminderPicker.offsets;
        const meta = reminderPicker.sticky !== store.isSticky(task.id) ? {sticky: reminderPicker.sticky} : {};
        if (Object.keys(payload).length > 2)
            store.mutate("update", payload, meta);
        else if (meta.sticky !== undefined)
            store.setSticky(task.id, meta.sticky);
        closeRequested();
    }
    function reset() {
        titleField.text = task.title;
        notesField.text = task.content;
        dateField.text = task.date;
        timeField.text = task.time;
        priorityPicker.value = task.priority;
        reminderPicker.offsets = (task.reminders || []).slice();  // after time: allDay may reset it
        reminderPicker.sticky = store.isSticky(task.id);
        remindersOpen = false;
        armedDelete = false;
        titleField.invalid = timeField.invalid = dateField.invalid = false;
    }
    onEditingChanged: if (editing) { reset(); Qt.callLater(() => titleField.forceActiveFocus()); }

    implicitHeight: editing ? editor.implicitHeight + 16 : 46
    radius: DesktopStyle.i3 ? 0 : (Appearance.controlRadius + 2)
    color: editing ? Appearance.card : keyboardCurrent || rowMouse.containsMouse ? Appearance.hover : "transparent"
    border.width: keyboardCurrent && !editing ? 1.5 : 0
    border.color: deleteArmed ? Theme.red : Theme.accent
    Behavior on color { ColorAnimation { duration: 120 } }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !row.editing
        cursorShape: Qt.PointingHandCursor
        onClicked: row.editRequested(row.task.id)
    }
    // Compact view.
    RowLayout {
        visible: !row.editing
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 10
        spacing: 10
        Rectangle {
            id: check
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            radius: DesktopStyle.i3 ? 0 : 5
            color: checkMouse.containsMouse ? Theme.alpha(row.priorityColor, .25) : "transparent"
            border.width: 1.5
            border.color: row.task.priority ? row.priorityColor : Theme.muted
            Text {
                anchors.centerIn: parent
                visible: checkMouse.containsMouse
                text: "check"
                color: row.task.priority ? row.priorityColor : Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 14
            }
            MouseArea {
                id: checkMouse
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.store.mutate("complete", {id: row.task.id, projectId: row.task.projectId})
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: row.task.title
                color: Theme.text
                elide: Text.ElideRight
                font.family: Appearance.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
            }
            Text {
                Layout.fillWidth: true
                text: row.task.projectName
                visible: text.length > 0
                color: Theme.muted
                elide: Text.ElideRight
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
        }
        Text {
            visible: (row.task.reminders || []).length > 0
            text: row.store.isSticky(row.task.id) ? "notifications_active" : "notifications"
            color: Theme.muted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 14
        }
        Text {
            visible: row.deleteArmed
            text: Language.tr("Supr otra vez para borrar", "Del again to delete")
            color: Theme.red
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        Text {
            visible: !row.deleteArmed
            text: row.schedule
            color: row.task.overdue ? Theme.red : Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
            font.features: ({"tnum": 1})
        }
    }
    // Inline editor.
    ColumnLayout {
        id: editor
        visible: row.editing
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 6
        Keys.onEscapePressed: row.closeRequested()
        TaskField {
            id: titleField
            Layout.fillWidth: true
            placeholder: Language.tr("Título", "Title")
            nextItem: notesField.input
            previousItem: timeField.input
            onAccepted: row.save()
            onEscaped: row.closeRequested()
        }
        TaskField {
            id: notesField
            Layout.fillWidth: true
            pixelSize: 12
            placeholder: Language.tr("Notas", "Notes")
            nextItem: dateField.input
            previousItem: titleField.input
            onAccepted: row.save()
            onEscaped: row.closeRequested()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TaskField {
                id: dateField
                Layout.preferredWidth: 104
                placeholder: "AAAA-MM-DD"
                nextItem: timeField.input
                previousItem: notesField.input
                onAccepted: row.save()
                onEscaped: row.closeRequested()
            }
            TaskField {
                id: timeField
                Layout.preferredWidth: 84
                placeholder: "8:00 PM"
                nextItem: titleField.input
                previousItem: dateField.input
                onAccepted: row.save()
                onEscaped: row.closeRequested()
            }
            PriorityPicker {
                id: priorityPicker
                Layout.fillWidth: true
            }
        }
        Rectangle {
            Layout.preferredHeight: 24
            Layout.fillWidth: true
            radius: Appearance.controlRadius
            color: bellMouse.containsMouse || row.remindersOpen ? Appearance.hover : Appearance.control
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6
                Text {
                    text: reminderPicker.sticky ? "notifications_active" : reminderPicker.offsets.length ? "notifications" : "notifications_off"
                    color: reminderPicker.offsets.length ? Theme.accent : Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                }
                Text {
                    Layout.fillWidth: true
                    text: reminderPicker.offsets.length ? reminderPicker.summary
                        : timeField.text.trim() ? Language.tr("Sin recordatorio (avisa al empezar)", "No reminder (notifies at start)")
                        : Language.tr("Sin recordatorio", "No reminder")
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                Text {
                    text: row.remindersOpen ? "expand_less" : "expand_more"
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                }
            }
            MouseArea {
                id: bellMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: row.remindersOpen = !row.remindersOpen
            }
        }
        ReminderPicker {
            id: reminderPicker
            Layout.fillWidth: true
            visible: row.remindersOpen
            allDay: timeField.text.trim() === ""
            onDone: row.remindersOpen = false
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            DesktopButton {
                text: row.armedDelete ? Language.tr("Confirmar borrado", "Confirm delete") : Language.tr("Borrar", "Delete")
                onClicked: {
                    if (!row.armedDelete) { row.armedDelete = true; return; }
                    row.closeRequested();
                    row.store.mutate("delete", {id: row.task.id, projectId: row.task.projectId});
                }
                contentItem: Text {
                    text: row.armedDelete ? Language.tr("Confirmar borrado", "Confirm delete") : Language.tr("Borrar", "Delete")
                    color: Theme.red
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Item { Layout.fillWidth: true }
            DesktopButton {
                text: Language.tr("Cancelar", "Cancel")
                flat: true
                onClicked: row.closeRequested()
            }
            DesktopButton {
                text: Language.tr("Guardar", "Save")
                primary: true
                onClicked: row.save()
            }
        }
    }

    // Four TickTick priorities as small flag chips.
    component PriorityPicker: Row {
        id: picker
        property int value: 0
        spacing: 2
        Repeater {
            model: [{v: 0, c: Theme.muted, n: Language.tr("Sin prioridad", "None")},
                    {v: 1, c: Theme.blue, n: Language.tr("Baja", "Low")},
                    {v: 3, c: Theme.orange, n: Language.tr("Media", "Medium")},
                    {v: 5, c: Theme.red, n: Language.tr("Alta", "High")}]
            Rectangle {
                id: chip
                required property var modelData
                width: 28
                height: 30
                radius: Appearance.controlRadius
                color: picker.value === modelData.v ? Theme.alpha(modelData.c, .22) : chipMouse.containsMouse ? Appearance.hover : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "flag"
                    color: chip.modelData.c
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    font.variableAxes: ({"FILL": picker.value === chip.modelData.v ? 1 : 0})
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: picker.value = chip.modelData.v
                }
            }
        }
    }
}
