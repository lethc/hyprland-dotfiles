.pragma library
.import "Countdowns.js" as Countdowns
// The TickTick widgets of the desktop: which ones there are, how the ones that
// share a side stack up, and the wording of the tasks and habits they show.

var IDS = ["countdowns", "today", "habits"];
var GAP = 12;
// A widget dropped this close to its place in the column goes to it.
var NEAR = 36;
// Where each one keeps its options in state/desktop.json.
function key(id) { return id === "countdowns" ? "countdown" : id; }
function title(id, language) {
    return {
        countdowns: language.tr("Cuentas regresivas", "Countdowns"),
        today: language.tr("Hoy", "Today"),
        habits: language.tr("Hábitos", "Habits")
    }[id] || id;
}
function icon(id) { return {countdowns: "hourglass_top", today: "today", habits: "track_changes"}[id] || "widgets"; }
function orderOf(value) {
    const known = Array.isArray(value) ? value.filter((id, index) => IDS.indexOf(id) >= 0 && value.indexOf(id) === index) : [];
    return known.concat(IDS.filter(id => known.indexOf(id) < 0));
}

// ------------------------------------------------------------------ columns
// `list` holds the widgets on a monitor, from top to bottom: {id, place, w, h},
// where place is the share of the free space on each side (Countdowns.place).
// The ones whose sides touch form a column.
function columns(list, areaW) {
    let groups = [];
    list.forEach((entry, index) => {
        const left = Countdowns.place(entry.place[0], entry.w, areaW);
        const box = {entry: entry, index: index, left: left, right: left + entry.w};
        const joined = groups.filter(group => group.some(other => box.left < other.right && other.left < box.right));
        groups = groups.filter(group => joined.indexOf(group) < 0)
            .concat([[].concat.apply([box], joined).sort((a, b) => a.index - b.index)]);
    });
    return groups;
}
// Each widget goes where it was placed, or below the one above it; the ones
// that would leave the bottom push the column up.
function stack(list, areaW, areaH) {
    const result = {};
    for (const group of columns(list, areaW)) {
        let top = 0;
        for (const box of group) {
            const y = Math.max(top, Countdowns.place(box.entry.place[1], box.entry.h, areaH));
            result[box.entry.id] = {x: box.left, y: y, w: box.entry.w, h: box.entry.h};
            top = y + box.entry.h + GAP;
        }
        let bottom = areaH - Countdowns.MARGIN;
        for (const box of group.slice().reverse()) {
            const rect = result[box.entry.id];
            rect.y = Math.min(rect.y, bottom - rect.h);
            bottom = rect.y - GAP;
        }
        // A column taller than the monitor starts at the top.
        const over = Math.min(0, result[group[0].entry.id].y);
        for (const box of group) result[box.entry.id].y -= over;
    }
    return result;
}
// How many rows each list shows so that its column fits. `h` is the height with
// all its `rows`; a widget without `rowHeight` keeps its size.
function fit(list, areaW, areaH) {
    const result = {};
    for (const group of columns(list, areaW)) {
        const lists = group.map(box => box.entry).filter(entry => entry.rowHeight > 0);
        for (const entry of lists) result[entry.id] = entry.rows;
        let over = group.reduce((sum, box) => sum + box.entry.h, (group.length - 1) * GAP) - (areaH - 2 * Countdowns.MARGIN);
        while (over > 0) {
            const longest = lists.reduce((best, entry) => result[entry.id] > (best ? result[best.id] : 1) ? entry : best, null);
            if (!longest) break;
            --result[longest.id];
            over -= longest.rowHeight;
        }
    }
    return result;
}
// Where a widget lands when it is let go at x, y: over a column it joins it,
// in the nearest slot; elsewhere it stays there. Returns the new order, its
// place and the resulting rectangles.
function drop(list, id, x, y, areaW, areaH) {
    const moved = list.find(entry => entry.id === id);
    const others = list.filter(entry => entry.id !== id);
    const rects = stack(others, areaW, areaH);
    const place = [Countdowns.shareOf(x, moved.w, areaW), Countdowns.shareOf(y, moved.h, areaH)];
    let most = 0;
    for (const entry of others) {
        const rect = rects[entry.id];
        const shared = (Math.min(x + moved.w, rect.x + rect.w) - Math.max(x, rect.x)) / Math.min(moved.w, rect.w);
        if (shared >= .5 && shared > most) {
            most = shared;
            place[0] = entry.place[0];
        }
    }
    const landed = (index, share) => {
        const next = others.slice();
        next.splice(index, 0, Object.assign({}, moved, {place: [place[0], share]}));
        return {order: next.map(entry => entry.id), place: [place[0], share], spots: stack(next, areaW, areaH)};
    };
    const left = Countdowns.place(place[0], moved.w, areaW);
    const column = others.filter(entry => left < rects[entry.id].x + rects[entry.id].w && rects[entry.id].x < left + moved.w);
    if (!column.length)
        return landed(list.indexOf(moved), place[1]);
    let best = null, distance = Infinity, slot = 0;
    for (let i = 0; i <= column.length; ++i) {
        const index = i < column.length ? others.indexOf(column[i]) : others.indexOf(column[i - 1]) + 1;
        const option = landed(index, column[Math.max(0, i - 1)].place[1]);
        const away = Math.abs(option.spots[id].y - y);
        if (away < distance) {
            best = option;
            distance = away;
            slot = index;
        }
    }
    const covers = column.some(entry => y < rects[entry.id].y + rects[entry.id].h && rects[entry.id].y < y + moved.h);
    return covers || distance <= NEAR ? best : landed(slot, place[1]);
}

// ------------------------------------------------------------------ wording
function counter(done, total, language) {
    return total ? language.tr(done + " de " + total, done + " of " + total) : "";
}
// At the end of a task: its time, or since when it is late.
function taskTime(task, language) {
    if (!task.overdue) return task.allDay ? "" : task.time;
    const p = task.date.split("-").map(Number);
    return new Date(p[0], p[1] - 1, p[2], 12).toLocaleDateString(language.locale, "d MMM").replace(/\./g, "");
}
function unit(habit, language) {
    const one = habit.goal === 1;
    return {
        count: one ? language.tr("vez", "time") : language.tr("veces", "times"),
        cup: one ? language.tr("vaso", "cup") : language.tr("vasos", "cups"),
        page: one ? language.tr("página", "page") : language.tr("páginas", "pages"),
        milliliter: "ml", minute: "min", hour: "h", kilometer: "km"
    }[String(habit.unit).toLowerCase()] || habit.unit;
}
function habitDetail(habit, language) {
    const parts = [];
    if (habit.numeric)
        parts.push(language.tr(habit.value + " de " + habit.goal, habit.value + " of " + habit.goal) + " " + unit(habit, language));
    if (habit.streak)
        parts.push(habit.streak === 1 ? language.tr("1 día seguido", "1 day in a row")
            : language.tr(habit.streak + " días seguidos", habit.streak + " days in a row"));
    return parts.length ? parts.join(" · ") : habit.done ? language.tr("Hecho", "Done") : language.tr("Sin marcar", "Not checked in");
}
// TickTick sends the name of its drawing; the habit's own name helps when it
// is one of the plain ones.
var HABIT_ICONS = [
    [/water|agua|drink|hidrat/, "water_drop"],
    [/read|leer|lectura|book|libro/, "menu_book"],
    [/medit|yoga|breath|respir/, "self_improvement"],
    [/sleep|dormir|bed|rest\b/, "bedtime"],
    [/early|madrug|wake|despert/, "wb_sunny"],
    [/run|correr|jog/, "directions_run"],
    [/walk|caminar|andar|step/, "directions_walk"],
    [/exercis|ejercicio|gym|gimnasio|workout|entren|fitness|stretch|estira/, "fitness_center"],
    [/cycl|bici|bike/, "directions_bike"],
    [/swim|nadar/, "pool"],
    [/fruit|fruta|vegetable|verdura|eat|comer|breakfast|desayun|meal/, "nutrition"],
    [/medic|pill|pastilla|vitamin/, "pill"],
    [/study|estudi|learn|aprend|word|language|idioma/, "school"],
    [/write|escrib|journal|diario/, "edit_note"],
    [/music|guitar|piano|música/, "music_note"],
    [/smok|fumar/, "smoke_free"],
    [/clean|limpi|tidy|orden/, "cleaning_services"],
    [/money|ahorr|save/, "savings"],
    [/teeth|dient|brush/, "dentistry"],
    [/code|program/, "code"]
];
function habitIcon(habit) {
    for (const text of [habit.icon, habit.name]) {
        const name = String(text || "").toLowerCase();
        const match = HABIT_ICONS.find(entry => entry[0].test(name));
        if (match) return match[1];
    }
    return "task_alt";
}
