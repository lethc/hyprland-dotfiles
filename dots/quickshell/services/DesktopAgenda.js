.pragma library
.import "TickTickAgenda.js" as Agenda
// What the Now, Week and Progress widgets say about TickTick's tasks. A day is
// "YYYY-MM-DD" and `now` is in milliseconds.

const MINUTE = 60000;
// How long a task without an end counts as the current one.
const GRACE = 15;

function shifted(day, days) {
    const date = Agenda.noon(day);
    date.setDate(date.getDate() + days);
    return Agenda.key(date);
}
function capital(text) { return text.charAt(0).toUpperCase() + text.slice(1); }
// "Hoy", "Mañana", "Domingo" or "3 ene".
function dayLabel(day, today, language) {
    if (day === today) return language.tr("Hoy", "Today");
    if (day === shifted(today, 1)) return language.tr("Mañana", "Tomorrow");
    const near = day > today && day < shifted(today, 7);
    return capital(Agenda.noon(day).toLocaleDateString(language.locale, near ? "dddd" : "d MMM").replace(/\./g, ""));
}
function length(minutes) {
    const hours = Math.floor(minutes / 60), rest = minutes % 60;
    return !hours ? rest + " min" : hours + " h" + (rest ? " " + rest + " min" : "");
}

// --------------------------------------------------------------------- now
function endOf(task) {
    if (!task.until) return task.startsAt + GRACE * MINUTE;
    const day = (task.endDate || task.date).split("-").map(Number), clock = task.until.split(":").map(Number);
    return new Date(day[0], day[1] - 1, day[2], clock[0], clock[1]).getTime();
}
// The timed task under way or the next one today, and what comes after it:
// {task, running, minutes, share, after}. Without any, task is null.
function moment(tasks, now) {
    const today = Agenda.key(new Date(now));
    const timed = (tasks || []).filter(task => !task.allDay).sort((a, b) => a.startsAt - b.startsAt);
    const running = timed.filter(task => task.startsAt <= now && now < endOf(task)).pop() || null;
    const ahead = timed.filter(task => task.startsAt > now && task.date === today);
    const task = running || ahead[0] || null;
    const later = (tasks || []).filter(other => other.date > today)
        .sort((a, b) => a.date < b.date ? -1 : a.date > b.date ? 1 : Agenda.compare(a, b));
    const result = {task: task, running: !!running, minutes: 0, share: 0, after: ahead.filter(other => other !== task)[0] || later[0] || null};
    if (running) {
        const end = endOf(task);
        result.minutes = Math.ceil((task.until ? end - now : now - task.startsAt) / MINUTE);
        result.share = task.until ? (now - task.startsAt) / (end - task.startsAt) : 1;
    } else if (task) {
        // The bar fills during the last hour.
        result.minutes = Math.ceil((task.startsAt - now) / MINUTE);
        result.share = Math.max(0, 1 - result.minutes / 60);
    }
    return result;
}
function headline(moment, language) {
    const time = length(moment.minutes);
    if (!moment.running) return language.tr("En ", "In ") + time;
    if (moment.task.until) return language.tr((moment.minutes === 1 ? "Queda " : "Quedan ") + time, time + " left");
    return moment.minutes ? language.tr("Empezó hace " + time, "Started " + time + " ago") : language.tr("Ahora", "Now");
}
function clock(task) { return task.allDay ? "" : task.time + (task.until ? "–" + task.until : ""); }

// -------------------------------------------------------------------- week
// The seven days of the week `offset` weeks away, with the open tasks of each.
// `first` is the locale's first day (0 is Sunday).
function week(tasks, today, offset, first) {
    const days = Agenda.byDay(tasks);
    const start = shifted(today, offset * 7 - (Agenda.noon(today).getDay() - first + 7) % 7);
    const seen = {};
    const result = [];
    for (let n = 0; n < 7; ++n) {
        const day = shifted(start, n), list = days[day] || [];
        for (const task of list) seen[task.id] = true;
        result.push({day: day, number: Agenda.noon(day).getDate(), count: list.length, today: day === today, past: day < today});
    }
    return {days: result, total: Object.keys(seen).length};
}
function weekTitle(week, offset, language) {
    if (!offset) return language.tr("Semana", "Week");
    const text = day => Agenda.noon(day).toLocaleDateString(language.locale, "d MMM").replace(/\./g, "");
    return text(week.days[0].day) + " – " + text(week.days[6].day);
}
// The tasks of a day, or the next ones from today on, each once: [{day, task}].
function agenda(tasks, today, day) {
    const days = Agenda.byDay(tasks);
    if (day) return (days[day] || []).map(task => ({day: day, task: task}));
    const seen = {}, result = [];
    for (const key of Object.keys(days).filter(key => key >= today).sort())
        for (const task of days[key])
            if (!seen[task.id]) {
                seen[task.id] = true;
                result.push({day: key, task: task});
            }
    return result;
}

// ---------------------------------------------------------------- progress
// What was finished in each of the last seven days, today last.
function progress(done, today) {
    const days = [];
    for (let n = 6; n >= 0; --n) {
        const day = shifted(today, -n);
        days.push({day: day, today: !n, count: (done || []).filter(task => task.date === day).length});
    }
    return {days: days, total: days.reduce((sum, day) => sum + day.count, 0), today: days[6].count,
            most: Math.max(...days.map(day => day.count))};
}
