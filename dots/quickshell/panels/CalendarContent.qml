pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/TickTickAgenda.js" as Agenda

Item {
    id: cal
    property bool compact: false
    property bool showClose: true
    // Stretch the views to the height given, instead of keeping their own.
    property bool fill: false
    // The TickTick service; with it, every view shows its tasks.
    property var store: null
    readonly property bool planning: fill && !!store
    readonly property var agenda: planning ? Agenda.byDay(store.scheduled) : ({})
    readonly property var finished: planning ? Agenda.byDay(store.completed) : ({})
    // Completed tasks are read a year at a time, for the year on screen, and
    // only while someone is looking: the host sets `active`.
    property bool active: false
    readonly property int shownYear: selected.getFullYear()
    onShownYearChanged: loadHistory()
    onActiveChanged: loadHistory()
    function loadHistory() {
        if (active && planning)
            store.loadYear(shownYear);
    }
    property string title: Language.t("Calendario")
    readonly property string day: today.date.toLocaleDateString(interfaceLocale, "ddd d MMM")
    readonly property string stamp: day + " · " + today.date.toLocaleTimeString(interfaceLocale, AppearanceSettings.clock?.clock24Hour ? "HH:mm" : "h:mm AP")
    readonly property int inset: compact ? 16 : 20
    readonly property real contentWidth: width - inset * 2
    implicitWidth: 376
    implicitHeight: compact ? 356 : 452
    signal closeRequested
    property date selected: new Date()
    readonly property var interfaceLocale: Language.locale
    property string view: "Month"

    function dateAt(y, m, d) {
        return new Date(y, m, d, 12);
    }
    function same(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    function shift(n) {
        let y = selected.getFullYear(), m = selected.getMonth(), d = selected.getDate();
        if (view === "Year")
            y += n;
        else if (view === "Month")
            m += n;
        else
            d += n * (view === "Week" ? 7 : 1);
        if (view === "Month" || view === "Year")
            d = Math.min(d, dateAt(y, m + 1, 0).getDate());
        selected = dateAt(y, m, d);
    }
    function viewName(value) {
        return ({
                Year: Language.t("Año"),
                Month: Language.t("Mes"),
                Week: Language.t("Semana"),
                Day: Language.t("Día")
            })[value] || value;
    }
    function tasksOn(date) {
        return agenda[Agenda.key(date)] || [];
    }
    function doneOn(date) {
        return finished[Agenda.key(date)] || [];
    }
    function habitsOn(date) {
        if (!planning)
            return [];
        // A year's data also holds the check-ins of the year before.
        const year = date.getFullYear(), entry = store.habitData[year] || store.habitData[year + 1];
        return entry ? Agenda.habitsOn(entry.items, date, today.date) : [];
    }
    function future(date) {
        return Agenda.key(date) > Agenda.key(today.date);
    }
    function overdueOn(date) {
        return planning && same(date, today.date) ? store.scheduled.filter(task => task.overdue) : [];
    }
    function tint(task) {
        return task.priority === 5 ? Theme.red : task.priority === 3 ? Theme.orange : task.priority === 1 ? Theme.blue : Theme.accent;
    }
    // First run or a rejected token: there is nothing to show until connected.
    readonly property bool disconnected: planning && !!store.needsToken
    readonly property bool tokenOpen: !!tokenForm.item && tokenForm.item.opened
    // The task sheet or the token form over the views.
    readonly property bool composing: tokenOpen || !!newTask.item && newTask.item.opened
    function openToken() {
        if (!tokenForm.item)
            return;
        closeSheet();
        tokenForm.item.opened = true;
        Qt.callLater(() => tokenForm.item.focusField());
    }
    // For the date shown, or the one given (the keybind asks for today).
    function compose(date) {
        if (disconnected) {
            openToken();
            return;
        }
        if (!newTask.item)
            return;
        newTask.item.startNew();
        newTask.item.day = date || selected;
        Qt.callLater(() => newTask.item.focusTitle());
    }
    // Escape: one step back. False when there was nothing to close.
    function dismiss() {
        if (!composing)
            return false;
        if (tokenOpen)
            tokenForm.item.opened = false;
        else
            newTask.item.back();
        return true;
    }
    function closeSheet() {
        if (newTask.item)
            newTask.item.opened = false;
        if (tokenForm.item)
            tokenForm.item.opened = false;
    }
    // The list row an edit started on by keyboard, to go back to; -1 by mouse.
    property int editedRow: -1
    function editTask(task, byKeyboard) {
        if (!newTask.item)
            return;
        editedRow = byKeyboard && agendaLoader.item ? agendaLoader.item.cursor : -1;
        newTask.item.edit(task);
    }
    function reopenSheet(last) {
        newTask.item.opened = true;
        if (last)
            newTask.item.focusLast();
        else
            newTask.item.focusTitle();
    }
    function weekStart(d) {
        return dateAt(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7);
    }

    Connections {
        target: cal.planning ? cal.store : null
        ignoreUnknownSignals: true
        function onReconnected() {
            cal.loadHistory();
        }
    }
    SystemClock {
        id: today

        precision: SystemClock.Minutes
    }
    GlassSurface {
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        border.width: 0
        focus: true
        Keys.onEscapePressed: if (!cal.dismiss()) cal.closeRequested()

        Column {
            spacing: cal.compact ? 8 : 14
            width: cal.contentWidth
            x: cal.inset
            y: cal.inset

            Row {
                id: titleRow
                spacing: 6
                width: parent.width
                height: cal.compact ? 28 : 32
                Label {
                    font.bold: true
                    font.pixelSize: cal.compact ? 16 : 18
                    height: cal.compact ? 28 : 32
                    text: cal.title
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - (cal.showClose ? 88 : 54) - (cal.planning && !cal.disconnected ? 72 : 0)
                }
                ChoiceChip {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 48
                    text: Language.t("Hoy")
                    onClicked: cal.selected = new Date()
                }
                ChoiceChip {
                    objectName: "calendar-token"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    visible: cal.planning && !cal.disconnected
                    chosen: cal.tokenOpen
                    text: "key"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    // The button's own padding would elide the icon away.
                    leftPadding: 0
                    rightPadding: 0
                    Accessible.name: Language.tr("Cambiar el token de TickTick", "Change the TickTick token")
                    onClicked: cal.tokenOpen ? cal.closeSheet() : cal.openToken()
                }
                ChoiceChip {
                    objectName: "calendar-new-task"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    visible: cal.planning && !cal.disconnected
                    chosen: cal.composing
                    text: cal.composing ? "×" : "+"
                    Accessible.name: cal.composing ? Language.tr("Cerrar la hoja de tarea", "Close the task sheet") : Language.tr("Nueva tarea", "New task")
                    onClicked: cal.composing ? cal.closeSheet() : cal.compose()
                }
                ChoiceChip {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    visible: cal.showClose
                    text: "×"
                    onClicked: cal.closeRequested()
                }
            }
            DesktopButton {
                id: connect
                objectName: "calendar-connect"
                visible: cal.disconnected
                width: parent.width
                height: 34
                primary: true
                text: Language.tr("Conectar TickTick", "Connect TickTick")
                onClicked: cal.openToken()
            }
            Row {
                width: parent.width
                height: 28
                spacing: 6
                Repeater {
                    model: ["Year", "Month", "Week", "Day"]
                    ChoiceChip {
                        required property string modelData
                        width: (cal.contentWidth - 18) / 4
                        text: cal.viewName(modelData)
                        chosen: cal.view === modelData
                        onClicked: cal.view = modelData
                    }
                }
            }
            Row {
                spacing: 8
                width: parent.width
                height: 28

                ChoiceChip {
                    width: 28
                    text: "‹"

                    onClicked: cal.shift(-1)
                }
                Label {
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                    height: 28
                    horizontalAlignment: Text.AlignHCenter
                    text: cal.view === "Year" ? String(cal.selected.getFullYear()) : cal.view === "Month" ? cal.selected.toLocaleDateString(cal.interfaceLocale, "MMMM yyyy") : cal.view === "Week" ? Language.t("Semana del ") + cal.weekStart(cal.selected).toLocaleDateString(cal.interfaceLocale, "dd MMM") : cal.selected.toLocaleDateString(cal.interfaceLocale, "dd MMM yyyy")
                    verticalAlignment: Text.AlignVCenter
                    width: parent.width - 72
                }
                ChoiceChip {
                    width: 28
                    text: "›"

                    onClicked: cal.shift(1)
                }
            }
            Item {
                id: views
                readonly property int natural: cal.compact ? 190 : 240
                // Whatever the three rows above and the footer, when shown, leave.
                height: cal.fill ? Math.max(natural, cal.height - 2 * cal.inset - titleRow.height - 56 - 3 * parent.spacing - (note.text !== "" ? 1 + note.height + 2 * parent.spacing : 0) - (cal.disconnected ? connect.height + parent.spacing : 0)) : natural
                width: parent.width

                Flickable {
                    anchors.fill: parent
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    contentHeight: months.height
                    visible: !cal.planning && cal.view === "Year"
                    ScrollBar.vertical: ScrollBar {
                        width: 4
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? 0.45 : 0 }
                        background: Item {}
                    }

                    Grid {
                        id: months

                        columnSpacing: 12
                        columns: 2
                        rowSpacing: 12

                        Repeater {
                            model: 12

                            Rectangle {
                                id: monthCard
                                required property int index
                                width: (cal.contentWidth - 12) / 2
                                height: miniMonth.height + 46
                                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
                                color: Appearance.control
                                Label {
                                    x: 10; y: 10
                                    font.pixelSize: 11
                                    font.bold: true
                                    text: cal.dateAt(cal.selected.getFullYear(), monthCard.index, 1).toLocaleDateString(cal.interfaceLocale, "MMMM")
                                }
                                MonthGrid {
                                    id: miniMonth
                                    x: 6; y: 34
                                    cell: (monthCard.width - 12) / 7
                                    compact: true
                                    month: monthCard.index
                                }
                            }
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: cal.planning && cal.view === "Year"
                    sourceComponent: CalendarYear {
                        objectName: "calendar-year"
                        year: cal.shownYear
                        today: today.date
                        selected: cal.selected
                        locale: cal.interfaceLocale
                        pending: cal.agenda
                        done: cal.finished
                        onPicked: day => {
                            cal.selected = day;
                            cal.view = "Month";
                        }
                    }
                }
                MonthGrid {
                    id: monthGrid
                    cell: cal.contentWidth / 7
                    visible: cal.view === "Month"
                    // Six weeks under the day names.
                    rowHeight: cal.planning ? Math.max(30, Math.min(48, Math.floor((views.height * 0.55 - 22) / 6))) : cal.fill ? Math.floor((views.height - 22) / 6) : cal.compact ? 26 : 34
                    dayWidth: cal.fill ? Math.min(46, cell - 6, rowHeight - (cal.planning ? 2 : 6)) : cal.compact ? 25 : 32
                    marks: cal.planning
                }
                Loader {
                    active: cal.planning && (cal.view === "Month" || cal.view === "Day")
                    y: cal.view === "Month" ? monthGrid.height + 10 : 0
                    width: parent.width
                    height: parent.height - y
                    id: agendaLoader
                    sourceComponent: CalendarAgenda {
                        objectName: "calendar-agenda"
                        onTabbed: cal.reopenSheet(false)
                        onBacktabbed: cal.reopenSheet(true)
                        onEditRequested: (task, byKeyboard) => cal.editTask(task, byKeyboard)
                        store: cal.store
                        locale: cal.interfaceLocale
                        day: cal.selected
                        tasks: cal.tasksOn(cal.selected)
                        overdue: cal.overdueOn(cal.selected)
                        done: cal.doneOn(cal.selected)
                        habits: cal.habitsOn(cal.selected)
                        future: cal.future(cal.selected)
                        heading: cal.selected.toLocaleDateString(cal.interfaceLocale, cal.view === "Day" ? "dddd d 'de' MMMM" : "dddd d")
                    }
                }
                // With the whole height to use, the week reads as a list.
                Column {
                    width: parent.width
                    spacing: 6
                    visible: cal.fill && cal.view === "Week"
                    Repeater {
                        model: 7
                        Rectangle {
                            id: weekRow
                            required property int index
                            readonly property date date: cal.dateAt(cal.weekStart(cal.selected).getFullYear(), cal.weekStart(cal.selected).getMonth(), cal.weekStart(cal.selected).getDate() + index)
                            readonly property bool selected: cal.same(date, cal.selected)
                            objectName: "week-row-" + index
                            width: parent.width
                            height: Math.floor((views.height - 36) / 7)
                            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
                            color: selected ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : rowHover.containsMouse ? Appearance.hover : Appearance.control
                            readonly property var tasks: cal.tasksOn(date)
                            // Habits reached out of the day's; none counted ahead of time.
                            readonly property var habits: cal.future(date) ? [] : cal.habitsOn(date)
                            readonly property int reached: habits.filter(habit => habit.done).length
                            readonly property int lines: Math.max(1, Math.floor((height - 8) / 16))
                            Label {
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: cal.planning ? -8 : 0
                                font.pixelSize: 20
                                font.bold: true
                                color: weekRow.selected && DesktopStyle.kali ? Appearance.menuAccentInk : cal.same(weekRow.date, today.date) ? Theme.accent : Theme.text
                                text: weekRow.date.getDate()
                            }
                            Label {
                                x: cal.planning ? 16 : 60
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.verticalCenterOffset: cal.planning ? 13 : 0
                                color: weekRow.selected && DesktopStyle.kali ? Appearance.menuAccentInk : Theme.muted
                                font.pixelSize: cal.planning ? 10 : 12
                                text: weekRow.date.toLocaleDateString(cal.interfaceLocale, cal.planning ? "ddd" : "dddd")
                            }
                            Row {
                                objectName: "week-habits"
                                visible: weekRow.habits.length > 0
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3
                                readonly property color tint: weekRow.reached === weekRow.habits.length ? Theme.accent : Theme.muted
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: weekRow.reached === weekRow.habits.length ? "check_circle" : "radio_button_unchecked"
                                    color: parent.tint
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 12
                                }
                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: parent.tint
                                    font.pixelSize: 10
                                    text: weekRow.reached + "/" + weekRow.habits.length
                                }
                            }
                            Column {
                                visible: cal.planning
                                x: 62
                                width: parent.width - x - (weekRow.habits.length ? 48 : 10)
                                anchors.verticalCenter: parent.verticalCenter
                                Repeater {
                                    // The last line counts what does not fit.
                                    model: !cal.planning ? [] : weekRow.tasks.length > weekRow.lines ? weekRow.tasks.slice(0, weekRow.lines - 1) : weekRow.tasks
                                    Row {
                                        id: weekTask
                                        required property var modelData
                                        height: 16
                                        spacing: 6
                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: cal.tint(weekTask.modelData)
                                        }
                                        Label {
                                            width: weekRow.width - (weekRow.habits.length ? 128 : 90)
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            textFormat: Text.PlainText
                                            font.pixelSize: 11
                                            text: (weekTask.modelData.allDay ? "" : weekTask.modelData.time + "  ") + weekTask.modelData.title
                                        }
                                    }
                                }
                                Label {
                                    visible: weekRow.tasks.length > weekRow.lines
                                    height: 16
                                    color: Theme.muted
                                    font.pixelSize: 10
                                    text: "+" + (weekRow.tasks.length - weekRow.lines + 1) + Language.tr(" más", " more")
                                }
                            }
                            MouseArea {
                                id: rowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    cal.selected = weekRow.date;
                                    cal.view = "Day";
                                }
                            }
                        }
                    }
                }
                Column {
                    spacing: 16
                    visible: !cal.fill && cal.view === "Week"
                    width: parent.width

                    Row {
                        Repeater {
                            model: 7

                            Item {
                                id: weekDay

                                readonly property date date: cal.dateAt(cal.weekStart(cal.selected).getFullYear(), cal.weekStart(cal.selected).getMonth(), cal.weekStart(cal.selected).getDate() + index)
                                required property int index

                                height: 80
                                width: cal.contentWidth / 7

                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: Theme.muted
                                    font.pixelSize: 10
                                    text: weekDay.date.toLocaleDateString(cal.interfaceLocale, "ddd")
                                }
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    color: cal.same(weekDay.date, cal.selected) ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : weekHover.containsMouse ? Appearance.hover : Appearance.control
                                    height: 34
                                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 11)
                                    width: 34
                                    y: 25

                                    Label {
                                        anchors.centerIn: parent
                                        color: cal.same(weekDay.date, cal.selected) ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.accent) : Theme.text
                                        text: weekDay.date.getDate()
                                    }
                                }
                                MouseArea {
                                    id: weekHover

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        cal.selected = weekDay.date;
                                        cal.view = "Day";
                                    }
                                }
                            }
                        }
                    }
                    Label {
                        color: Theme.muted
                        font.pixelSize: 11
                        text: Language.t("Selecciona un día para abrirlo.")
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: !cal.planning && cal.view === "Day"

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.muted
                        text: cal.selected.toLocaleDateString(cal.interfaceLocale, "dddd")
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        font.pixelSize: cal.compact ? 48 : 64
                        font.bold: true
                        text: cal.selected.getDate()
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cal.selected.toLocaleDateString(cal.interfaceLocale, "MMMM yyyy")
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Theme.accent
                        font.pixelSize: 11
                        text: cal.same(cal.selected, today.date) ? Language.t("Hoy") : ""
                    }
                }
            }
            Rectangle {
                visible: note.text !== ""
                color: Appearance.divider
                height: 1
                width: parent.width
            }
            Label {
                id: note
                visible: text !== ""
                color: Theme.muted
                font.pixelSize: 10
                elide: Text.ElideRight
                width: parent.width
                text: {
                    const tick = cal.store;
                    if (cal.view === "Year") {
                        if (!cal.planning)
                            return Language.t("Desplázate para ver todos los meses");
                        if (tick.historyError)
                            return tick.historyError;
                        if (tick.loadingHistory && !tick.history[cal.shownYear])
                            return Language.tr("Cargando las completadas…", "Loading completed tasks…");
                        const within = day => day.startsWith(cal.shownYear + "-");
                        const done = tick.completed.filter(task => within(task.date)).length;
                        const waiting = tick.scheduled.filter(task => within(task.date)).length;
                        return cal.shownYear + " · " + done + Language.tr(" completadas · ", " completed · ") + waiting + Language.tr(" pendientes", " pending");
                    }
                    if (!tick)
                        return Language.t("Sin calendarios conectados");
                    // The connect button above says it.
                    if (tick.needsToken)
                        return "";
                    if (tick.error || tick.habitError)
                        return tick.error || tick.habitError;
                    if (tick.saving)
                        return Language.tr("Guardando en TickTick…", "Saving to TickTick…");
                    if (tick.loading && !tick.scheduled.length)
                        return Language.tr("Cargando TickTick…", "Loading TickTick…");
                    return "";
                }
            }
        }
        // Dims the view under the new-task sheet; a click there closes it.
        Rectangle {
            visible: cal.composing
            x: cal.inset - 6
            y: newTask.y
            width: cal.contentWidth + 12
            height: parent.height - y - 6
            radius: DesktopStyle.i3 ? 0 : 14
            color: Theme.alpha(Theme.background, .6)
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: cal.closeSheet()
                onWheel: wheel => wheel.accepted = true
            }
        }
        Loader {
            id: tokenForm
            active: cal.planning
            x: newTask.x
            y: newTask.y
            width: newTask.width
            sourceComponent: CalendarToken {
                objectName: "calendar-token-form"
                store: cal.store
            }
        }
        Loader {
            id: newTask
            active: cal.planning
            x: cal.inset - 6
            y: cal.inset + titleRow.height + (cal.compact ? 8 : 14)
            width: cal.contentWidth + 12
            sourceComponent: CalendarTaskSheet {
                objectName: "calendar-task-sheet"
                store: cal.store
                today: today.date
                locale: cal.interfaceLocale
                hasList: !!agendaLoader.item && agendaLoader.item.rows > 0
                onCreated: day => cal.selected = day
                onEditEnded: {
                    if (cal.editedRow >= 0 && agendaLoader.item)
                        agendaLoader.item.focusList(cal.editedRow);
                    cal.editedRow = -1;
                }
                onListRequested: {
                    if (agendaLoader.item && agendaLoader.item.focusList())
                        opened = false;
                    else
                        focusTitle();
                }
            }
        }
    }

    component Label: Text {
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    component MonthGrid: Column {
        id: grid

        property real cell: cal.contentWidth / 7
        property bool compact: false
        property real rowHeight: compact ? 18 : cal.compact ? 26 : 34
        property real dayWidth: compact ? 18 : cal.compact ? 25 : 32
        property bool marks: false
        property int month: cal.selected.getMonth()
        property int year: cal.selected.getFullYear()

        spacing: 2

        Row {
            Repeater {
                model: Language.english ? ["M", "T", "W", "T", "F", "S", "S"] : ["L", "M", "X", "J", "V", "S", "D"]

                Label {
                    required property string modelData

                    color: Theme.muted
                    font.pixelSize: grid.compact ? 9 : 10
                    height: grid.compact ? 14 : cal.compact ? 18 : 20
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    width: grid.cell
                }
            }
        }
        Grid {
            columns: 7

            Repeater {
                model: 42

                Item {
                    id: day

                    readonly property bool current: date.getMonth() === grid.month
                    readonly property date date: cal.dateAt(grid.year, grid.month, 1 - (cal.dateAt(grid.year, grid.month, 1).getDay() + 6) % 7 + index)
                    required property int index
                    readonly property bool selected: current && cal.same(date, cal.selected)
                    readonly property var tasks: grid.marks ? cal.tasksOn(date) : []

                    objectName: grid.marks ? "calendar-day-" + Agenda.key(date) : ""
                    height: grid.rowHeight
                    width: grid.cell

                    Rectangle {
                        anchors.centerIn: parent
                        color: day.selected ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : hover.containsMouse ? Appearance.hover : "transparent"
                        height: width
                        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : grid.compact ? 5 : 10)
                        width: grid.dayWidth

                        Row {
                            objectName: "calendar-marks"
                            visible: day.tasks.length > 0
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            spacing: 2
                            opacity: day.current ? 1 : .45
                            Repeater {
                                model: day.tasks.slice(0, 3)
                                Rectangle {
                                    required property var modelData
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: cal.tint(modelData)
                                }
                            }
                        }
                        Label {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: day.tasks.length ? -3 : 0
                            color: day.selected ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.accent) : !day.current ? Theme.alpha(Theme.text, 0.35) : cal.same(day.date, today.date) ? Theme.accent : Theme.text
                            font.pixelSize: grid.compact ? 9 : grid.dayWidth > 34 ? 15 : 12
                            font.weight: day.selected || cal.same(day.date, today.date) ? Font.DemiBold : Font.Normal
                            text: day.date.getDate()
                        }
                    }
                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        onClicked: {
                            cal.selected = day.date;
                            if (grid.compact)
                                cal.view = "Month";
                        }
                        onDoubleClicked: {
                            cal.selected = day.date;
                            cal.view = "Day";
                        }
                    }
                }
            }
        }
    }
}
