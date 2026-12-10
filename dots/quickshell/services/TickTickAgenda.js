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
