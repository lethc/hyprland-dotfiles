.pragma library

// Pure reminder rules for TickTickState (tests: tests/qml/tst_ticktick_reminders.qml).

// Timed tasks that have not started more than five minutes ago, soonest first.
function upcoming(tasks, now) {
    return tasks.filter(t => !t.allDay && t.startsAt > now - 5 * 60000)
        .sort((a, b) => a.startsAt - b.startsAt);
}

// When a task notifies: the reminders set in TickTick (absolute ms), or, for a
// timed task without any, the moment it starts. All-day tasks without
// reminders stay silent. Snoozes add one-off points.
function triggers(task, snoozes) {
    const own = task.alerts && task.alerts.length ? task.alerts : task.allDay ? [] : [task.startsAt];
    return own.concat((snoozes && snoozes[task.id]) || []);
}

// Points the clock passed since the previous tick. Each key fires once;
// anything older than two minutes (startup, resume from suspend) is skipped.
// Returns {fired: [{task, at}] (one per task, its latest point), task, at, keys};
// task/at describe the most urgent one for the bar chip.
function due(tasks, lastTick, now, shown, snoozes) {
    const fired = [];
    const keys = [];
    for (const task of tasks) {
        let latest = null;
        for (const point of triggers(task, snoozes)) {
            const key = task.id + ":" + point;
            if (point > lastTick && point <= now + 1000 && now - point < 120000 && !shown[key]) {
                keys.push(key);
                if (latest === null || point > latest)
                    latest = point;
            }
        }
        if (latest !== null)
            fired.push({task, at: latest});
    }
    // Latest point first; ties: the task that starts first.
    fired.sort((a, b) => b.at - a.at || a.task.startsAt - b.task.startsAt);
    return {fired, keys, task: fired.length ? fired[0].task : null, at: fired.length ? fired[0].at : 0};
}

function minutesUntil(task, now) {
    return Math.round((task.startsAt - now) / 60000);
}

// "30 min antes", "A tiempo", "1 día antes"... for an offset in minutes
// relative to the start (all-day: relative to local midnight).
function describe(offset, allDay, english) {
    const t = (es, en) => english ? en : es;
    if (allDay) {
        const day = Math.floor(offset / 1440), minutes = ((offset % 1440) + 1440) % 1440;
        const clock = String(Math.floor(minutes / 60)).padStart(2, "0") + ":" + String(minutes % 60).padStart(2, "0");
        if (day === 0) return t("El mismo día a las ", "Same day at ") + clock;
        if (day === -1) return t("El día anterior a las ", "Day before at ") + clock;
        return t(-day + " días antes a las ", -day + " days before at ") + clock;
    }
    if (offset === 0) return t("A tiempo", "On time");
    const before = offset < 0, value = Math.abs(offset);
    const unit = value % 1440 === 0 ? [value / 1440, t(value === 1440 ? "día" : "días", value === 1440 ? "day" : "days")]
        : value % 60 === 0 ? [value / 60, t(value === 60 ? "hora" : "horas", value === 60 ? "hour" : "hours")]
        : [value, "min"];
    return unit[0] + " " + unit[1] + " " + (before ? t("antes", "before") : t("después", "after"));
}

// Custom entry: "10", "10m", "2h", "1d", "1h30m" before the start. Returns a
// negative offset in minutes, or null.
function parseCustom(text) {
    const value = String(text || "").trim().toLowerCase().replace(/\s+/g, "");
    const match = /^(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m?)?$/.exec(value);
    if (!value || !match || (!match[1] && !match[2] && !match[3]))
        return null;
    const minutes = Number(match[1] || 0) * 1440 + Number(match[2] || 0) * 60 + Number(match[3] || 0);
    return minutes > 0 && minutes <= 30 * 1440 ? -minutes : null;
}
