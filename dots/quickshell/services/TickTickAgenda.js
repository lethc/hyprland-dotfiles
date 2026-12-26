.pragma library

// Groups normalized TickTick tasks by the days they cover, for the calendar.
// A day is "YYYY-MM-DD", as the adapter writes it.

const MAX_SPAN = 62;  // Longer tasks are listed on their first two months only.

function key(date) {
    const pad = n => (n < 10 ? "0" : "") + n;
    return date.getFullYear() + "-" + pad(date.getMonth() + 1) + "-" + pad(date.getDate());
}

// All-day first, then by clock time; priority breaks ties.
function compare(a, b) {
    return (a.allDay ? 0 : 1) - (b.allDay ? 0 : 1) || a.time.localeCompare(b.time)
        || b.priority - a.priority || a.title.localeCompare(b.title);
}

function byDay(tasks) {
    const days = {};
    for (const task of tasks || []) {
        const parts = task.date.split("-").map(Number);
        const end = task.endDate || task.date;
        for (let n = 0; n < MAX_SPAN; n++) {
            // Noon keeps the step on the next day across clock changes.
            const day = key(new Date(parts[0], parts[1] - 1, parts[2] + n, 12));
            if (n && day > end)
                break;
            (days[day] = days[day] || []).push(task);
        }
    }
    for (const day in days)
        days[day].sort(compare);
    return days;
}

// ------------------------------------------------------------------ habits
// Habits come from `ticktick.py habits`: their schedule and, by day,
// {value, done} check-ins.

function noon(day) {
    const parts = day.split("-").map(Number);
    return new Date(parts[0], parts[1] - 1, parts[2], 12);
}

function due(habit, date) {
    const day = key(date);
    if (habit.start && day < habit.start || habit.skip.indexOf(day) >= 0)
        return false;
    if (habit.weekdays.length)
        return habit.weekdays.indexOf(date.getDay()) >= 0;
    if (habit.interval > 1 && habit.start)
        return Math.round((noon(day) - noon(habit.start)) / 86400000) % habit.interval === 0;
    return true;
}

// Done due days in a row up to `date`. Today still pending does not break it;
// an "N times a week" habit has no daily streak.
function streak(habit, date, today) {
    if (habit.timesPerWeek)
        return 0;
    const now = key(today);
    const cursor = noon(key(date) > now ? now : key(date));
    let count = 0;
    for (let n = 0; n < 800; n++) {
        const day = key(cursor);
        if (habit.checkins[day] && habit.checkins[day].done)
            count++;
        else if (due(habit, cursor) && day !== now)
            break;
        cursor.setDate(cursor.getDate() - 1);
    }
    return count;
}

// A check-in adds one step towards the goal; on a reached goal it clears it.
function checkin(habit, date) {
    const value = habit.done ? 0 : habit.numeric ? Math.min(habit.goal, habit.value + habit.step) : habit.goal;
    return {habitId: habit.id, date: key(date), value: value, goal: habit.goal};
}

// The habits of one day: the ones due, and any other with a record on it.
function habitsOn(habits, date, today) {
    const day = key(date);
    const result = [];
    for (const habit of habits || []) {
        const entry = habit.checkins[day] || {value: 0, done: false};
        if (!entry.value && !entry.done && !due(habit, date))
            continue;
        result.push({id: habit.id, name: habit.name, icon: habit.icon, color: habit.color, numeric: habit.numeric, goal: habit.goal,
            step: habit.step, unit: habit.unit, total: habit.total, value: entry.value,
            done: entry.done, streak: streak(habit, date, today)});
    }
    return result;
}
