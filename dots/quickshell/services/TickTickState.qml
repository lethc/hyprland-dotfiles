pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "TickTickReminders.js" as Reminders
import "TickTickAgenda.js" as Agenda

// One TickTick model for every bar: today's tasks, a serialized edit queue and
// the clock-driven reminder. Panels and chips only read state and call actions.
Scope {
    id: tick

    // Reminders come from TickTick (set in the app or in the panel); a timed
    // task without any notifies when it starts. Each one shows the bar chip
    // and a desktop notification with Completar / Posponer / Ver tareas.
    property int reminderSeconds: 30
    property int snoozeMinutes: 10
    property int refreshMinutes: 5

    property var tasks: []
    // Every open task with a date, future ones included, for the calendar.
    property var scheduled: []
    // Completed tasks and habits of the years the calendar has shown, read one
    // request at a time.
    property var history: ({})
    readonly property var completed: Object.keys(history).reduce((items, year) => items.concat(history[year].items), [])
    // year -> habits with the check-ins of that year and the one before.
    property var habitData: ({})
    property var historyQueue: []
    property string historyError: ""
    property string habitError: ""
    readonly property bool loadingHistory: historian.running || historyQueue.length > 0
    // What was finished today and today's habits. Like the countdowns, they are
    // only read ahead of time while something shows them (the desktop widgets).
    // doneDays is how many days back the finished ones go (1 is only today).
    property int doneDays: 0
    property bool doneRead: false
    property var done: []
    readonly property var doneToday: done.filter(task => task.date === localDay)
    // New tasks for today on their way to TickTick.
    readonly property var adding: (current ? [current] : []).concat(queue).filter(item => item.action === "create")
        .map(item => JSON.parse(item.payload)).filter(task => !task.date || task.date === localDay).map(task => task.title)
    property bool habitsWanted: false
    readonly property int year: Number(localDay.slice(0, 4))
    readonly property var habits: habitData[year] ? habitData[year].items : null
    readonly property var habitsToday: Agenda.habitsOn(habits, Agenda.noon(localDay), Agenda.noon(localDay))
    property var projects: []
    // The countdowns with the days left, nearest first. They are only read
    // while something shows them (the desktop widget).
    property bool countdownsWanted: false
    property var countdowns: []
    property string countdownDay: ""
    property string countdownError: ""
    property bool countdownsAgain: false
    property string today: ""
    property string error: ""
    property string partialError: ""
    property bool connected: true
    // First run or rejected token: the panel shows the token form.
    property bool needsToken: false
    property string connectError: ""
    property string pendingToken: ""
    readonly property bool connecting: connector.running
    property real fetchedAt: 0
    readonly property bool loading: fetcher.running
    readonly property bool saving: worker.running || queue.length > 0
    readonly property bool busy: loading || saving
    property var queue: []
    property bool refreshPending: false
    property var current: null

    // Reminder state shared by every bar.
    property var reminderTask: null
    property real reminderAt: 0
    property bool reminderVisible: false
    property bool reminderHeld: false
    property real lastTick: 0
    property var shown: ({})
    property var snoozes: ({})
    // Per-task "constant reminder" (notification stays until acted on). It is
    // a local preference, kept in state/ticktick.json; TickTick has no field.
    property var sticky: ({})
    property bool stateReady: false

    readonly property date now: clock.date
    readonly property var upcoming: Reminders.upcoming(tasks, now.getTime())
    readonly property var next: upcoming.length ? upcoming[0] : null

    signal panelRequested(string output)
    // The keybind: a new task in the calendar of the focused bar.
    signal createRequested
    // A token was just accepted.
    signal reconnected
    signal saved(string action)
    // TickTick did not take an edit.
    signal rejected(string action, var payload)

    function minutesUntil(task) {
        return task ? Reminders.minutesUntil(task, now.getTime()) : 0;
    }
    function relative(task) {
        const minutes = minutesUntil(task);
        if (minutes <= 0)
            return minutes > -5 ? Language.tr("Ahora", "Now") : Language.tr("Empezó", "Started");
        if (minutes < 60)
            return Language.tr("En " + minutes + " min", "In " + minutes + " min");
        const hours = Math.floor(minutes / 60), rest = minutes % 60;
        return Language.tr("En " + hours + " h", "In " + hours + " h") + (rest ? " " + rest + " min" : "");
    }

    // Reads a year's completed tasks and habits, unless read in the last
    // refresh period.
    function loadYear(year) {
        for (const kind of ["completed", "habits"]) {
            const entry = (kind === "habits" ? habitData : history)[year];
            if (entry && Date.now() - entry.at < refreshMinutes * 60000)
                continue;
            if (!(historian.running && historian.year === year && historian.kind === kind))
                enqueueYear(kind, year);
        }
    }
    function enqueueYear(kind, year) {
        if (!historyQueue.some(item => item.kind === kind && item.year === year))
            historyQueue = historyQueue.concat([{kind, year}]);
        readHistory();
    }
    function readHistory() {
        if (historian.running || !historyQueue.length)
            return;
        historian.kind = historyQueue[0].kind;
        historian.year = historyQueue[0].year;
        historyQueue = historyQueue.slice(1);
        historian.command = ["python3", Paths.script("ticktick.py"), historian.kind, String(historian.year)];
        historian.running = true;
    }
    // A task just completed belongs in this year's history.
    function expireHistory() {
        const year = now.getFullYear();
        if (history[year])
            enqueueYear("completed", year);
    }
    // Shows a check-in at once; the next read replaces it with TickTick's.
    function applyCheckin(payload) {
        const next = Object.assign({}, habitData);
        for (const year in next) {
            const items = next[year].items.map(habit => {
                if (habit.id !== payload.habitId)
                    return habit;
                const checkins = Object.assign({}, habit.checkins);
                checkins[payload.date] = {value: payload.value, done: payload.value >= payload.goal};
                return Object.assign({}, habit, {checkins});
            });
            next[year] = {items, at: next[year].at};
        }
        habitData = next;
    }
    function refresh() {
        if (fetcher.running) {
            refreshPending = true;
            return;
        }
        refreshPending = false;
        fetcher.command = ["python3", Paths.script("ticktick.py"), "today"].concat(doneDays ? ["done", String(doneDays)] : []);
        fetcher.running = true;
        refreshCountdowns();
        refreshHabits();
    }
    function refreshHabits() {
        if (habitsWanted && !(historian.running && historian.kind === "habits" && historian.year === year))
            enqueueYear("habits", year);
    }
    onHabitsWantedChanged: refreshHabits()
    onDoneDaysChanged: if (doneDays) refresh()
    // The saved copy answers at once, at startup, after midnight and without a
    // connection; TickTick's answer then replaces it.
    function refreshCountdowns() {
        if (!countdownsWanted)
            return;
        if (counter.running) {
            countdownsAgain = true;
            return;
        }
        countdownsAgain = false;
        readCountdowns(countdownDay !== localDay);
    }
    function readCountdowns(cached) {
        counter.cached = cached;
        counter.command = ["python3", Paths.script("ticktick.py"), "countdowns"].concat(cached ? ["cached"] : []);
        counter.running = true;
    }
    onCountdownsWantedChanged: refreshCountdowns()
    // action: create | update | complete | delete | checkin. Payload is passed as one
    // literal argv value, never through a shell.
    // meta.sticky (optional) sets the constant-reminder preference.
    function mutate(action, payload, meta) {
        if (!["create", "update", "complete", "delete", "checkin"].includes(action))
            return;
        meta = meta || {};
        if (action === "update" && meta.sticky !== undefined)
            setSticky(payload.id, meta.sticky);
        queue = queue.concat([{action, payload: JSON.stringify(payload), meta}]);
        if (action === "complete" && doneDays) {
            const task = tasks.find(t => t.id === payload.id);
            if (task)
                done = done.concat([Object.assign({}, task, {date: localDay, time: Qt.formatTime(now, "HH:mm")})]);
        }
        if (action === "complete" || action === "delete") {
            tasks = tasks.filter(t => t.id !== payload.id);  // optimistic
            scheduled = scheduled.filter(t => t.id !== payload.id);
            setSticky(payload.id, false);
        }
        if (action === "checkin")
            applyCheckin(payload);
        drain();
    }
    function drain() {
        if (worker.running || !queue.length)
            return;
        current = queue[0];
        queue = queue.slice(1);
        worker.command = ["python3", Paths.script("ticktick.py"), current.action, current.payload];
        worker.running = true;
    }
    // The token goes to the adapter on stdin; it is never in argv or env and
    // is dropped from memory as soon as it has been written.
    function connect(token) {
        token = String(token || "").trim();
        if (!token || connector.running)
            return;
        connectError = "";
        pendingToken = token;
        connector.command = ["python3", Paths.script("ticktick.py"), "connect"];
        connector.running = true;
    }
    function isSticky(id) {
        return sticky[id] === true;
    }
    function setSticky(id, value) {
        if (!id || isSticky(id) === !!value)
            return;
        const next = Object.assign({}, sticky);
        if (value)
            next[id] = true;
        else
            delete next[id];
        sticky = next;
        if (stateReady)
            stateFile.setText(JSON.stringify({sticky: next}, null, 2));
    }
    function snooze(task) {
        const next = Object.assign({}, snoozes);
        next[task.id] = (next[task.id] || []).concat([now.getTime() + snoozeMinutes * 60000]);
        snoozes = next;
    }
    function notify(task) {
        const persistent = isSticky(task.id);
        const when = task.allDay ? Language.tr("Hoy", "Today") : task.time + (task.until ? "–" + task.until : "");
        const body = (task.allDay ? "" : relative(task) + " · ") + when + (task.projectName ? " · " + task.projectName : "");
        notifier.createObject(tick, {
            task,
            command: ["notify-send", "-a", "TickTick", "-i", "appointment-soon",
                "-u", persistent ? "critical" : "normal", "-t", persistent ? "0" : "10000"]
                .concat(persistent ? ["-h", "boolean:x-quickshell-sticky:true"] : [])
                .concat(["-A", "complete=" + Language.tr("Completar", "Complete"),
                    "-A", "snooze=" + Language.tr("Posponer " + snoozeMinutes + " min", "Snooze " + snoozeMinutes + " min"),
                    "-A", "open=" + Language.tr("Ver tareas", "Show tasks"),
                    "--", task.title, body])
        });
    }
    function handleAction(task, action) {
        if (action === "complete")
            mutate("complete", {id: task.id, projectId: task.projectId});
        else if (action === "snooze")
            snooze(task);
        else if (action === "open")
            panelRequested("");
    }
    function dismissReminder() {
        reminderVisible = false;
        reminderHeld = false;
        hideTimer.stop();
    }
    function showReminder(task, at) {
        reminderTask = task;
        reminderAt = at;
        reminderVisible = true;
        hideTimer.restart();
    }
    // Fire each trigger once, when the system clock passes it.
    function checkReminders() {
        const at = now.getTime();
        if (!lastTick) {
            lastTick = at;
            return;
        }
        const result = Reminders.due(tasks, lastTick, at, shown, snoozes);
        for (const key of result.keys)
            shown[key] = true;
        lastTick = at;
        for (const item of result.fired)
            notify(item.task);
        if (result.task)
            showReminder(result.task, result.at);
        else if (reminderTask && !tasks.some(t => t.id === reminderTask.id))
            dismissReminder();
    }

    onNowChanged: checkReminders()
    Component.onCompleted: refresh()

    // One notify-send per notification: with -A it waits and prints the
    // chosen action, so each reminder keeps its own process until closed.
    Component {
        id: notifier
        Process {
            id: note
            property var task
            running: true
            stdout: StdioCollector {
                onStreamFinished: if (text.trim()) tick.handleAction(note.task, text.trim())
            }
            onExited: Qt.callLater(() => note.destroy())
        }
    }
    FileView {
        id: stateFile
        path: Paths.ticktickState
        blockLoading: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data.sticky && typeof data.sticky === "object")
                    tick.sticky = data.sticky;
            } catch (e) {}
            tick.stateReady = true;
        }
        onLoadFailed: tick.stateReady = true  // First run: no file yet.
    }
    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
    Timer {
        interval: tick.refreshMinutes * 60000
        repeat: true
        running: true
        onTriggered: tick.refresh()
    }
    // A new day changes what "today" means; refetch right after midnight.
    property string localDay: Qt.formatDate(now, "yyyy-MM-dd")
    onLocalDayChanged: {
        if (today && localDay !== today)
            refresh();
        refreshCountdowns();
        refreshHabits();
    }
    Timer {
        id: hideTimer
        interval: tick.reminderSeconds * 1000
        onTriggered: if (!tick.reminderHeld) tick.reminderVisible = false
    }
    onReminderHeldChanged: if (!reminderHeld && reminderVisible) hideTimer.restart()
    Process {
        id: fetcher
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.version !== 1)
                        throw new Error("format");
                    if (!result.ok) {
                        tick.error = result.error;
                        tick.needsToken = result.code === "no-token" || result.code === "unauthorized";
                        tick.connected = !tick.needsToken;
                        return;
                    }
                    tick.error = "";
                    tick.connected = true;
                    tick.needsToken = false;
                    tick.partialError = result.partialError || "";
                    // Keep optimistic removals while an edit is still pending.
                    const edits = tick.queue.concat(tick.current ? [tick.current] : []);
                    const pending = edits.filter(item => item.action === "complete" || item.action === "delete")
                        .map(item => JSON.parse(item.payload).id);
                    if (result.done) {
                        tick.doneRead = true;
                        tick.done = result.done.concat(tick.done.filter(t => pending.includes(t.id) && !result.done.some(other => other.id === t.id)));
                    }
                    tick.tasks = result.tasks.filter(t => !pending.includes(t.id));
                    tick.scheduled = (result.scheduled || result.tasks).filter(t => !pending.includes(t.id));
                    tick.projects = result.projects;
                    tick.today = result.today;
                    tick.fetchedAt = result.fetchedAt;
                } catch (e) {
                    tick.error = Language.tr("No se pudo leer la respuesta de TickTick", "Could not read the TickTick response");
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                tick.error = Language.tr("No se pudo ejecutar el adaptador de TickTick", "Could not run the TickTick adapter");
            if (tick.refreshPending)
                Qt.callLater(tick.refresh);
        }
    }
    Process {
        id: counter
        property bool cached: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        tick.countdownError = result.error;
                        return;
                    }
                    // An empty copy only means that nothing was saved yet.
                    if (counter.cached && !result.countdowns.length)
                        return;
                    tick.countdowns = result.countdowns;
                    tick.countdownDay = result.today;
                    if (!counter.cached)
                        tick.countdownError = result.offline;
                } catch (e) {
                    tick.countdownError = Language.tr("No se pudieron leer las cuentas regresivas de TickTick", "Could not read the TickTick countdowns");
                }
            }
        }
        onExited: {
            if (counter.cached)
                Qt.callLater(tick.readCountdowns, false);
            else if (tick.countdownsAgain)
                Qt.callLater(tick.refreshCountdowns);
        }
    }
    Process {
        id: historian
        property string kind: ""
        property int year: 0
        stdout: StdioCollector {
            onStreamFinished: {
                const habits = historian.kind === "habits";
                let error = "";
                try {
                    const result = JSON.parse(text);
                    const entry = {[result.year]: {items: habits ? result.habits : result.completed, at: Date.now()}};
                    if (!result.ok)
                        error = result.error;
                    else if (habits) {
                        tick.habitData = Object.assign({}, tick.habitData, entry);
                        // Check-ins this answer may not have yet.
                        for (const item of (tick.current ? [tick.current] : []).concat(tick.queue))
                            if (item.action === "checkin")
                                tick.applyCheckin(JSON.parse(item.payload));
                    }
                    else
                        tick.history = Object.assign({}, tick.history, entry);
                } catch (e) {
                    error = Language.tr("No se pudo leer el historial de TickTick", "Could not read the TickTick history");
                }
                if (habits)
                    tick.habitError = error;
                else
                    tick.historyError = error;
            }
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                tick.historyError = Language.tr("No se pudo ejecutar el adaptador de TickTick", "Could not run the TickTick adapter");
            Qt.callLater(tick.readHistory);
        }
    }
    Process {
        id: connector
        stdinEnabled: true
        onStarted: {
            write(tick.pendingToken + "\n");
            tick.pendingToken = "";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        tick.connectError = result.error;
                        return;
                    }
                    tick.connectError = "";
                    tick.needsToken = false;
                    tick.connected = true;
                    tick.error = "";
                    // It may be another account: forget what the last one had.
                    tick.history = ({});
                    tick.done = [];
                    tick.doneRead = false;
                    tick.habitData = ({});
                    tick.historyError = "";
                    tick.habitError = "";
                    tick.reconnected();
                    tick.refresh();
                } catch (e) {
                    tick.connectError = Language.tr("No se pudo guardar el token", "Could not save the token");
                }
            }
        }
        onExited: (code, status) => {
            tick.pendingToken = "";
            if (code !== 0 || status !== 0)
                tick.connectError = Language.tr("No se pudo ejecutar el adaptador de TickTick", "Could not run the TickTick adapter");
        }
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                const action = tick.current?.action || "";
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        tick.error = result.error;
                        tick.rejected(action, JSON.parse(tick.current?.payload || "{}"));
                        if (result.code === "no-token" || result.code === "unauthorized") {
                            tick.needsToken = true;
                            tick.connected = false;
                        }
                    }
                    else {
                        tick.error = "";
                        if (action === "create" && tick.current?.meta?.sticky && result.task?.id)
                            tick.setSticky(result.task.id, true);
                        // The new task shows at once; the next read sorts it.
                        if (action === "create" && result.task?.date) {
                            tick.scheduled = tick.scheduled.concat([result.task]);
                            if (result.task.date <= tick.localDay)
                                tick.tasks = tick.tasks.concat([result.task]);
                        }
                        tick.saved(action);
                        if (action === "complete")
                            tick.expireHistory();
                    }
                } catch (e) {
                    tick.error = Language.tr("No se pudo guardar el cambio en TickTick", "Could not save the change to TickTick");
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                tick.error = Language.tr("No se pudo ejecutar el adaptador de TickTick", "Could not run the TickTick adapter");
            // Read the habits back once no other check-in is waiting, whether
            // TickTick took this one or not.
            if (tick.current?.action === "checkin" && !tick.queue.some(item => item.action === "checkin"))
                for (const year in tick.habitData)
                    tick.enqueueYear("habits", Number(year));
            tick.current = null;
            if (tick.queue.length)
                tick.drain();
            else
                tick.refresh();  // Re-read the server state after the last edit.
        }
    }
    IpcHandler {
        target: "ticktick"
        function toggle(): void { tick.createRequested(); }
        function refresh(): void { tick.refresh(); }
        // Shows the chip and sends the notification for the next timed task now.
        function remind(): void {
            if (!tick.next)
                return;
            tick.showReminder(tick.next, tick.now.getTime());
            tick.notify(tick.next);
        }
        function status(): string {
            return JSON.stringify({busy: tick.busy, error: tick.error, connected: tick.connected, needsToken: tick.needsToken,
                today: tick.today, fetchedAt: tick.fetchedAt, count: tick.tasks.length,
                next: tick.next ? {title: tick.next.title, startsAt: tick.next.startsAt} : null,
                reminderVisible: tick.reminderVisible});
        }
    }
}
