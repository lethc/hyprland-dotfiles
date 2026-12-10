pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../core"
import "../widgets"
import "../modules/tasks"
import "../modules/tasks/TaskTime.js" as TaskTime

// The calendar's "new task" sheet: every option of the TickTick panel plus the
// date and priority. Tab goes title, date, time, create, list, reminder,
// priority, then the day's list when there is one. It keeps its draft while
// closed.
Rectangle {
    id: sheet

    required property var store
    property date today: new Date()
    property date day: new Date()
    property bool opened: false
    // Whether the view under the sheet has a list Tab can move into.
    property bool hasList: false
    property var locale: Qt.locale()

    property string projectId: ""
    property int priority: 0
    property bool dateOpen: false
    property bool projectsOpen: false
    property bool remindersOpen: false
    // Until the picker is touched a timed task gets "on time" by default.
    property bool remindersTouched: false
    readonly property bool allDay: timeField.text.trim() === ""
    readonly property var reminders: remindersTouched ? reminderPicker.offsets : allDay ? [] : [0]
    readonly property var projects: [{id: "", name: Language.tr("Bandeja de entrada", "Inbox")}].concat(store.projects)
    readonly property string projectName: (projects.find(project => project.id === projectId) || projects[0]).name
    readonly property var priorities: [
        {value: 0, name: Language.tr("Ninguna", "None"), tint: Theme.muted},
        {value: 1, name: Language.tr("Baja", "Low"), tint: Theme.blue},
        {value: 3, name: Language.tr("Media", "Medium"), tint: Theme.orange},
        {value: 5, name: Language.tr("Alta", "High"), tint: Theme.red}]

    signal created(date day)
    // Focus leaving the form for the list below it.
    signal listRequested

    function focusTitle() {
        titleField.forceActiveFocus();
    }
    function focusLast() {
        priorityRow.forceActiveFocus();
    }
    function closePickers() {
        dateOpen = false;
        projectsOpen = false;
        remindersOpen = false;
    }
    // Escape closes an open picker first, then the sheet.
    function back() {
        if (dateOpen || projectsOpen || remindersOpen)
            closePickers();
        else
            opened = false;
    }
    function next() {
        if (hasList)
            listRequested();
        else
            focusTitle();
    }
    function previous() {
        if (hasList)
            listRequested();
        else
            focusLast();
    }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    function moveDay(days) {
        day = new Date(day.getFullYear(), day.getMonth(), day.getDate() + days, 12);
    }
    function moveMonth(months) {
        const last = new Date(day.getFullYear(), day.getMonth() + months + 1, 0).getDate();
        day = new Date(day.getFullYear(), day.getMonth() + months, Math.min(day.getDate(), last), 12);
    }
    function dayName(date) {
        const short = date.toLocaleDateString(locale, "ddd d MMM");
        if (sameDay(date, today))
            return Language.tr("Hoy", "Today") + " · " + short;
        if (sameDay(date, new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1, 12)))
            return Language.tr("Mañana", "Tomorrow") + " · " + short;
        return short + (date.getFullYear() === today.getFullYear() ? "" : " " + date.getFullYear());
    }
    function stepProject(step) {
        const ids = projects.map(project => project.id);
        const index = Math.max(0, Math.min(ids.length - 1, ids.indexOf(projectId) + step));
        projectId = ids[index];
        projectList.positionViewAtIndex(index, ListView.Contain);
    }
    function stepPriority(step) {
        const index = priorities.findIndex(item => item.value === priority);
        priority = priorities[Math.max(0, Math.min(priorities.length - 1, index + step))].value;
    }
    function openReminders() {
        dateOpen = false;
        projectsOpen = false;
        if (!remindersTouched) {
            reminderPicker.offsets = reminders;
            remindersTouched = true;
        }
        remindersOpen = true;
    }
    function create() {
        const title = titleField.text.trim(), time = TaskTime.parse(timeField.text);
        titleField.invalid = !title;
        timeField.invalid = time === null;
        if (!title || time === null || store.needsToken)
            return;
        const payload = {title: title, date: Qt.formatDate(day, "yyyy-MM-dd"), time: time,
            priority: priority, reminders: reminders};
        if (projectId)
            payload.projectId = projectId;
        store.mutate("create", payload, {sticky: reminderPicker.sticky});
        // The list and the date stay, to add several in a row.
        titleField.text = "";
        timeField.text = "";
        priority = 0;
        reminderPicker.offsets = [];
        reminderPicker.sticky = false;
        remindersTouched = false;
        closePickers();
        created(day);
        focusTitle();
    }

    onOpenedChanged: if (!opened) closePickers()

    visible: opened
    implicitHeight: form.implicitHeight + 20
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 14)
    color: Theme.surface
    border.width: 1
    border.color: Appearance.hairline

    // Clicks on the sheet never reach the calendar behind it.
    MouseArea {
        anchors.fill: parent
        onClicked: sheet.closePickers()
    }
    ColumnLayout {
        id: form
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 8

        TaskField {
            id: titleField
            objectName: "new-task-title"
            Layout.fillWidth: true
            placeholder: Language.tr("Nueva tarea…", "New task…")
            nextItem: dateChip
            onAccepted: sheet.create()
            onTextChanged: invalid = false
            onDownPressed: if (sheet.hasList) sheet.listRequested()
            Keys.onBacktabPressed: sheet.previous()
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Chip {
                id: dateChip
                objectName: "new-task-date"
                icon: "calendar_today"
                text: sheet.dayName(sheet.day)
                open: sheet.dateOpen
                Accessible.name: Language.tr("Fecha: ", "Date: ") + text
                KeyNavigation.tab: timeField.input
                KeyNavigation.backtab: titleField.input
                // Arrows change the day without opening the month.
                Keys.onLeftPressed: sheet.moveDay(-1)
                Keys.onRightPressed: sheet.moveDay(1)
                Keys.onUpPressed: sheet.moveDay(-7)
                Keys.onDownPressed: sheet.moveDay(7)
                onActivated: {
                    const open = !sheet.dateOpen;
                    sheet.closePickers();
                    sheet.dateOpen = open;
                }
            }
            TaskField {
                id: timeField
                objectName: "new-task-time"
                Layout.fillWidth: true
                pixelSize: 12
                placeholder: Language.tr("Hora (8pm)", "Time (8pm)")
                nextItem: createButton
                previousItem: dateChip
                onAccepted: sheet.create()
                onTextChanged: invalid = false
            }
            DesktopButton {
                id: createButton
                objectName: "new-task-create"
                text: Language.tr("Crear", "Create")
                primary: true
                implicitHeight: 30
                focusPolicy: Qt.StrongFocus
                KeyNavigation.tab: listChip
                KeyNavigation.backtab: timeField.input
                Keys.onReturnPressed: sheet.create()
                Keys.onEnterPressed: sheet.create()
                onClicked: sheet.create()
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: DesktopStyle.i3 ? 0 : (Appearance.controlRadius + 3)
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.text
                    visible: createButton.activeFocus
                }
            }
        }
        // The month, under the date chip that opens it.
        ColumnLayout {
            visible: sheet.dateOpen
            Layout.fillWidth: true
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                ChoiceChip {
                    implicitWidth: 28
                    text: "‹"
                    focusPolicy: Qt.NoFocus
                    onClicked: sheet.moveMonth(-1)
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: sheet.day.toLocaleDateString(sheet.locale, "MMMM yyyy")
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                ChoiceChip {
                    implicitWidth: 28
                    text: "›"
                    focusPolicy: Qt.NoFocus
                    onClicked: sheet.moveMonth(1)
                }
            }
            Grid {
                id: month
                columns: 7
                readonly property date first: new Date(sheet.day.getFullYear(), sheet.day.getMonth(), 1, 12)
                readonly property int offset: (first.getDay() + 6) % 7
                readonly property real cell: form.width / 7
                Repeater {
                    model: 42
                    Rectangle {
                        id: cellItem
                        required property int index
                        readonly property date date: new Date(month.first.getFullYear(), month.first.getMonth(), index - month.offset + 1, 12)
                        readonly property bool picked: sheet.sameDay(date, sheet.day)
                        objectName: "new-task-day-" + Qt.formatDate(date, "yyyy-MM-dd")
                        width: month.cell
                        height: 24
                        radius: DesktopStyle.i3 ? 0 : 6
                        color: picked ? Theme.accent : dayMouse.containsMouse ? Appearance.hover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: cellItem.date.getDate()
                            color: cellItem.picked ? Theme.onAccent : cellItem.date.getMonth() === month.first.getMonth() ? Theme.text : Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                        }
                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                sheet.day = cellItem.date;
                                sheet.dateOpen = false;
                            }
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Chip {
                id: listChip
                objectName: "new-task-list"
                icon: "list"
                text: sheet.projectName
                open: sheet.projectsOpen
                Layout.maximumWidth: form.width / 2 - 3
                Accessible.name: Language.tr("Lista: ", "List: ") + text
                KeyNavigation.tab: reminderChip
                KeyNavigation.backtab: createButton
                // Up/Down pick the list, Enter/Space show or hide all.
                Keys.onUpPressed: { sheet.openProjects(); sheet.stepProject(-1); }
                Keys.onDownPressed: { sheet.openProjects(); sheet.stepProject(1); }
                onActivated: sheet.projectsOpen ? sheet.projectsOpen = false : sheet.openProjects()
                onActiveFocusChanged: if (!activeFocus) sheet.projectsOpen = false
            }
            Chip {
                id: reminderChip
                objectName: "new-task-reminder"
                icon: reminderPicker.sticky ? "notifications_active" : sheet.reminders.length ? "notifications" : "notifications_off"
                text: sheet.remindersTouched ? reminderPicker.summary
                    : sheet.allDay ? Language.tr("Sin recordatorio", "No reminder") : Language.tr("A tiempo", "On time")
                open: sheet.remindersOpen
                Layout.maximumWidth: form.width / 2 - 3
                Accessible.name: Language.tr("Recordatorio: ", "Reminder: ") + text
                KeyNavigation.tab: priorityRow
                KeyNavigation.backtab: listChip
                // Focus opens the picker; Up/Down move, Space/Enter check.
                Keys.onUpPressed: reminderPicker.move(-1)
                Keys.onDownPressed: reminderPicker.move(1)
                Keys.onSpacePressed: reminderPicker.activateCurrent()
                Keys.onReturnPressed: reminderPicker.activateCurrent()
                Keys.onEnterPressed: reminderPicker.activateCurrent()
                onClicked: sheet.remindersOpen ? sheet.remindersOpen = false : sheet.openReminders()
                onActiveFocusChanged: {
                    if (activeFocus) {
                        sheet.openReminders();
                        reminderPicker.currentIndex = 0;
                    } else {
                        // Keep it open when the focus went into its custom field.
                        Qt.callLater(() => { if (!reminderPicker.editingCustom && !reminderChip.activeFocus) sheet.remindersOpen = false; });
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }
        ListView {
            id: projectList
            visible: sheet.projectsOpen
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 156)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: sheet.projects
            delegate: Rectangle {
                id: choice
                required property var modelData
                width: ListView.view.width
                height: 26
                radius: Appearance.controlRadius
                color: modelData.id === sheet.projectId ? Appearance.selection : choiceMouse.containsMouse ? Appearance.hover : "transparent"
                Text {
                    x: 8
                    width: parent.width - 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: choice.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                MouseArea {
                    id: choiceMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        sheet.projectId = choice.modelData.id;
                        sheet.projectsOpen = false;
                    }
                }
            }
        }
        ReminderPicker {
            id: reminderPicker
            Layout.fillWidth: true
            visible: sheet.remindersOpen
            allDay: sheet.allDay
            keyboardActive: reminderChip.activeFocus
            onDone: {
                sheet.remindersOpen = false;
                sheet.focusTitle();
            }
        }
        // One focus stop; the arrows choose.
        FocusScope {
            id: priorityRow
            objectName: "new-task-priority"
            Layout.fillWidth: true
            implicitHeight: 28
            activeFocusOnTab: true
            Accessible.role: Accessible.Slider
            Accessible.name: Language.tr("Prioridad: ", "Priority: ") + sheet.priorities.find(item => item.value === sheet.priority).name
            Keys.onLeftPressed: sheet.stepPriority(-1)
            Keys.onRightPressed: sheet.stepPriority(1)
            Keys.onUpPressed: sheet.stepPriority(1)
            Keys.onDownPressed: sheet.stepPriority(-1)
            Keys.onTabPressed: sheet.next()
            Keys.onBacktabPressed: reminderChip.forceActiveFocus()
            Keys.onReturnPressed: sheet.create()
            Keys.onEnterPressed: sheet.create()
            RowLayout {
                anchors.fill: parent
                spacing: 4
                Repeater {
                    model: sheet.priorities
                    Rectangle {
                        id: level
                        required property var modelData
                        readonly property bool chosen: sheet.priority === modelData.value
                        objectName: "new-task-priority-" + modelData.value
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: Appearance.controlRadius
                        color: chosen ? Appearance.selection : levelMouse.containsMouse ? Appearance.hover : Appearance.control
                        border.width: chosen && priorityRow.activeFocus ? 2 : 0
                        border.color: Theme.text
                        Row {
                            anchors.centerIn: parent
                            spacing: 3
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "flag"
                                color: level.modelData.tint
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 13
                                font.variableAxes: ({"FILL": level.modelData.value ? 1 : 0})
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: level.modelData.name
                                color: Theme.text
                                font.family: Appearance.uiFont
                                font.pixelSize: 11
                            }
                        }
                        MouseArea {
                            id: levelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sheet.priority = level.modelData.value
                        }
                    }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            visible: timeField.input.activeFocus || timeField.invalid || dateChip.activeFocus
            wrapMode: Text.Wrap
            text: dateChip.activeFocus ? Language.tr("←→ cambia el día · ↑↓ la semana · Enter abre el mes", "←→ day · ↑↓ week · Enter opens the month")
                : (timeField.invalid ? Language.tr("Hora no válida. ", "Invalid time. ") : "")
                    + Language.tr("Hora opcional: 8am, 8:30pm o 20:00. Sin hora, dura todo el día.", "Optional time: 8am, 8:30pm or 20:00. Without it, all day.")
            color: timeField.invalid ? Theme.red : Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        Text {
            Layout.fillWidth: true
            visible: text !== ""
            wrapMode: Text.Wrap
            text: sheet.store.needsToken ? Language.tr("Conecta TickTick desde su panel, en la barra", "Connect TickTick from its panel in the bar")
                : sheet.store.error ? sheet.store.error
                : sheet.store.saving ? Language.tr("Guardando en TickTick…", "Saving to TickTick…") : ""
            color: sheet.store.error || sheet.store.needsToken ? Theme.red : Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
    }

    function openProjects() {
        dateOpen = false;
        remindersOpen = false;
        projectsOpen = true;
    }

    // A pill that takes keyboard focus and opens a picker.
    component Chip: Rectangle {
        id: chip
        property string icon: ""
        property string text: ""
        property bool open: false
        signal clicked
        signal activated
        // From the texts themselves: the label's width follows the chip's.
        implicitWidth: glyph.implicitWidth + label.implicitWidth + 20
        implicitHeight: 26
        radius: DesktopStyle.i3 ? 0 : 13
        color: chipMouse.containsMouse || open ? Appearance.hover : Appearance.control
        border.width: activeFocus ? 2 : 0
        border.color: Theme.text
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Keys.onSpacePressed: chip.activated()
        Keys.onReturnPressed: chip.activated()
        Keys.onEnterPressed: chip.activated()
        onClicked: chip.activated()
        Row {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
                id: glyph
                anchors.verticalCenter: parent.verticalCenter
                text: chip.icon
                color: Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 14
            }
            Text {
                id: label
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, chip.width - glyph.width - 20))
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: chip.text
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }
}
