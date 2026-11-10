pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "TickTickReminders.js" as Reminders

// One TickTick model for every bar: today's tasks, a serialized edit queue and
// the clock-driven reminder. Panels and chips only read state and call actions.
Scope {
    id: tick

    // Reminder schedule: minutes before a timed task starts. TickTick's own
    // reminders on the task are added to these points.
    property var leadMinutes: [60, 30, 15, 5, 0]
    property int reminderSeconds: 30
    property int refreshMinutes: 5

    property var tasks: []
    property var projects: []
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

    readonly property date now: clock.date
    readonly property var upcoming: Reminders.upcoming(tasks, now.getTime())
    readonly property var next: upcoming.length ? upcoming[0] : null

    signal panelRequested(string output)
    signal saved(string action)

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

    function refresh() {
        if (fetcher.running) {
            refreshPending = true;
            return;
        }
        refreshPending = false;
        fetcher.command = ["python3", Paths.script("ticktick.py"), "today"];
        fetcher.running = true;
    }
    // action: create | update | complete | delete. Payload is passed as one
    // literal argv value, never through a shell.
    function mutate(action, payload) {
        if (!["create", "update", "complete", "delete"].includes(action))
            return;
        queue = queue.concat([{action, payload: JSON.stringify(payload)}]);
        if (action === "complete" || action === "delete")
            tasks = tasks.filter(t => t.id !== payload.id);  // optimistic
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
        const result = Reminders.due(tasks, leadMinutes, lastTick, at, shown);
        for (const key of result.keys)
            shown[key] = true;
        lastTick = at;
        if (result.task)
            showReminder(result.task, result.at);
        else if (reminderTask && !tasks.some(t => t.id === reminderTask.id))
            dismissReminder();
    }

    onNowChanged: checkReminders()
    Component.onCompleted: refresh()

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
    onLocalDayChanged: if (today && localDay !== today) refresh()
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
                    const pending = tick.queue.concat(tick.current ? [tick.current] : [])
                        .filter(item => item.action === "complete" || item.action === "delete")
                        .map(item => JSON.parse(item.payload).id);
                    tick.tasks = result.tasks.filter(t => !pending.includes(t.id));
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
                        if (result.code === "no-token" || result.code === "unauthorized") {
                            tick.needsToken = true;
                            tick.connected = false;
                        }
                    }
                    else {
                        tick.error = "";
                        tick.saved(action);
                    }
                } catch (e) {
                    tick.error = Language.tr("No se pudo guardar el cambio en TickTick", "Could not save the change to TickTick");
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                tick.error = Language.tr("No se pudo ejecutar el adaptador de TickTick", "Could not run the TickTick adapter");
            tick.current = null;
            if (tick.queue.length)
                tick.drain();
            else
                tick.refresh();  // Re-read the server state after the last edit.
        }
    }
    IpcHandler {
        target: "ticktick"
        function toggle(): void { tick.panelRequested(""); }
        function refresh(): void { tick.refresh(); }
        function remind(): void { if (tick.next) tick.showReminder(tick.next, tick.now.getTime()); }
        function status(): string {
            return JSON.stringify({busy: tick.busy, error: tick.error, connected: tick.connected, needsToken: tick.needsToken,
                today: tick.today, fetchedAt: tick.fetchedAt, count: tick.tasks.length,
                next: tick.next ? {title: tick.next.title, startsAt: tick.next.startsAt} : null,
                reminderVisible: tick.reminderVisible});
        }
    }
}
