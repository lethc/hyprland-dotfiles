.pragma library

// Pure reminder rules for TickTickState (tests: tests/qml/tst_ticktick_reminders.qml).

// Timed tasks that have not started more than five minutes ago, soonest first.
function upcoming(tasks, now) {
    return tasks.filter(t => !t.allDay && t.startsAt > now - 5 * 60000)
        .sort((a, b) => a.startsAt - b.startsAt);
}

// Lead points before a timed task plus TickTick's own reminders (absolute ms).
// All-day tasks only use the reminders configured in TickTick.
function triggers(task, leadMinutes) {
    const lead = task.allDay ? [] : leadMinutes.map(m => task.startsAt - m * 60000);
    return lead.concat(task.alerts || []);
}

// Triggers the clock passed since the previous tick. Each key fires once;
// anything older than two minutes (startup, resume from suspend) is skipped.
// Returns {task, at, keys}; task is null when nothing is due. When several
// fire together the latest one wins (ties: the task that starts first), so
// the chip shows the most urgent text.
function due(tasks, leadMinutes, lastTick, now, shown) {
    let best = null;
    const keys = [];
    for (const task of tasks) {
        for (const point of triggers(task, leadMinutes)) {
            const key = task.id + ":" + point;
            if (point > lastTick && point <= now + 1000 && now - point < 120000 && !shown[key]) {
                keys.push(key);
                if (!best || point > best.at || (point === best.at && task.startsAt < best.task.startsAt))
                    best = {task, at: point};
            }
        }
    }
    return {task: best ? best.task : null, at: best ? best.at : 0, keys};
}

function minutesUntil(task, now) {
    return Math.round((task.startsAt - now) / 60000);
}
