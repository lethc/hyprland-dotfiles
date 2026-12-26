import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "FocusTimer.js" as Logic
import "TickTickAgenda.js" as Agenda

// The focus timer of the desktop widget, one for every monitor. It survives a
// restart of the shell, and its sessions are kept in TickTick.
Scope {
    id: focus

    // {work, rest, long, rounds} in minutes, and whether TickTick keeps the
    // sessions.
    property var options: ({})
    readonly property var lengths: Logic.lengths(options)
    readonly property bool saves: options.save !== false
    // Something shows the time of today.
    property bool wanted: false

    property var timer: Logic.idle()
    // Today's sessions and the ones TickTick does not have yet.
    property var records: []
    // One that failed this often, or finished while TickTick does not keep
    // them, stays here only.
    readonly property int tries: 5
    property bool ready: false
    property real now: Date.now()
    readonly property bool active: Logic.active(timer)
    readonly property bool paused: timer.pausedAt > 0
    readonly property string phase: timer.phase
    readonly property var task: timer.task
    readonly property real remaining: Logic.remaining(timer, now)
    readonly property real share: active ? remaining / timer.length : 1
    readonly property string digits: Logic.digits(active ? remaining : lengths.work * 60000)

    // What TickTick has of today, plus what it does not have yet.
    property string readDay: ""
    property int readSeconds: 0
    property string error: ""
    readonly property string today: Agenda.key(new Date(now))
    readonly property int seconds: records.filter(record => !record.saved && Agenda.key(new Date(record.end)) === today)
        .reduce((sum, record) => sum + Logic.seconds(record), readDay === today ? readSeconds : 0)

    function change(state) {
        timer = state;
        store();
    }
    function store() {
        if (ready)
            storage.setText(JSON.stringify({timer: timer, records: records}, null, 2));
    }
    function keep(list) {
        const added = list.map(record => Object.assign({saved: false, tries: saves ? 0 : tries}, record));
        // A day later only the ones still to be sent matter.
        records = records.filter(record => !record.saved && now - record.end < 7 * 86400000).concat(added);
        store();
        send();
    }
    // task: undefined keeps the chosen one, null is none.
    function begin(task) {
        now = Date.now();
        if (Logic.active(timer))
            finish(Logic.stop(timer, now));
        change(Logic.start(timer, lengths, now, task === undefined ? undefined : brief(task)));
    }
    function brief(task) { return task ? {id: task.id, title: task.title} : null; }
    function choose(task) { change(Object.assign({}, timer, {task: brief(task)})); }
    function toggle() {
        now = Date.now();
        if (!active)
            begin();
        else
            change(paused ? Logic.resume(timer, now) : Logic.pause(timer, now));
    }
    function skip() {
        now = Date.now();
        if (active)
            finish(Logic.next(timer, lengths, now));
    }
    function stop() {
        now = Date.now();
        if (active)
            finish(Logic.stop(timer, now));
    }
    function finish(step) {
        change(step.state);
        if (step.record)
            keep([step.record]);
    }
    function check() {
        now = Date.now();
        const step = Logic.advance(timer, lengths, now);
        if (!step.ended.length)
            return;
        change(step.state);
        if (step.records.length)
            keep(step.records);
        const last = step.ended[step.ended.length - 1];
        if (now - last.at < 120000)
            announce(last.phase);
    }
    function announce(phase) {
        const work = phase === "work";
        const minutes = Math.round(timer.length / 60000);
        note.running = false;
        note.command = ["notify-send", "-a", Language.tr("Enfoque", "Focus"), "-i", "appointment-soon", "-t", "15000"]
            .concat(work ? [] : ["-A", "start=" + Language.tr("Empezar la sesión " + timer.round, "Start session " + timer.round)],
                    ["--", work ? Language.tr("Sesión terminada", "Session finished") : Language.tr("Se acabó el descanso", "The rest is over"),
                     work ? Language.tr("Descansa " + minutes + " min", "Rest for " + minutes + " min") : task?.title ?? ""]);
        note.running = true;
    }

    // ------------------------------------------------------------- TickTick
    function refresh() {
        if (wanted && !reader.running)
            reader.running = true;
        send();
    }
    // One at a time; the ones that fail wait for the next refresh.
    function send() {
        if (!saves || sender.running)
            return;
        const record = records.find(record => !record.saved && record.tries < tries && !sender.failed.includes(record.start));
        if (!record)
            return;
        sender.start = record.start;
        sender.taken = false;
        sender.command = ["python3", Paths.script("ticktick.py"), "focused",
            JSON.stringify({start: record.start, end: record.end, pause: record.pause, taskId: record.taskId})];
        sender.running = true;
    }
    function sent(start, taken) {
        records = records.map(record => record.start !== start ? record
            : Object.assign({}, record, {saved: taken, tries: record.tries + (taken ? 0 : 1)}));
        store();
    }
    onWantedChanged: refresh()
    onSavesChanged: send()
    onTodayChanged: refresh()

    Timer {
        interval: 1000
        repeat: true
        running: focus.ready && focus.active && !focus.paused
        onTriggered: focus.check()
    }
    Timer {
        interval: 5 * 60000
        repeat: true
        running: focus.wanted
        onTriggered: {
            focus.now = Date.now();
            sender.failed = [];
            focus.refresh();
        }
    }
    Process {
        id: reader
        command: ["python3", Paths.script("ticktick.py"), "focus"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    focus.error = result.ok ? "" : result.error;
                    if (result.ok) {
                        focus.readSeconds = result.seconds;
                        focus.readDay = result.today;
                    }
                } catch (e) {}
            }
        }
    }
    Process {
        id: sender
        property real start: 0
        property bool taken: false
        // The ones to leave for the next refresh.
        property var failed: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    sender.taken = result.ok;
                    focus.error = result.ok ? "" : result.error;
                } catch (e) {}
            }
        }
        onExited: {
            const record = focus.records.find(record => record.start === start);
            if (taken && record && focus.readDay === focus.today && Agenda.key(new Date(record.end)) === focus.today)
                focus.readSeconds += Logic.seconds(record);
            if (!taken)
                failed = failed.concat([start]);
            focus.sent(start, taken);
            Qt.callLater(focus.send);
        }
    }
    Process {
        id: note
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "start" && !focus.active) focus.begin()
        }
    }
    FileView {
        id: storage
        path: Paths.focusState
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (focus.ready)
                return;
            try {
                const data = JSON.parse(text());
                focus.timer = Logic.restore(data.timer);
                focus.records = Array.isArray(data.records) ? data.records : [];
            } catch (e) {}
            focus.ready = true;
            focus.check();
            focus.refresh();
        }
        onLoadFailed: focus.ready = true  // First run: no file yet.
    }
    IpcHandler {
        target: "focus"
        function toggle(): void { focus.toggle(); }
        function skip(): void { focus.skip(); }
        function stop(): void { focus.stop(); }
        function status(): string {
            return JSON.stringify({phase: focus.phase, paused: focus.paused, remaining: Math.ceil(focus.remaining / 1000),
                round: focus.timer.round, rounds: focus.lengths.rounds, task: focus.task?.title ?? "", today: focus.seconds, error: focus.error});
        }
    }
}
