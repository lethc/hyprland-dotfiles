.pragma library
// The vocabulary widget of the desktop: how the notes are read and which word
// comes next. Everything here is pure; EnglishState keeps the state.

var STYLES = ["card", "review", "compact", "list", "gap"];
var GROUPS = ["all", "word", "phrasal"];
// Minutes each word stays; 0 leaves it until it is changed by hand.
var PERIODS = [15, 30, 60, 180, 1440, 0];
var DAILY = 3;
var GOAL = 10;
// Days until a word that was known so many times in a row comes back.
var REST = [1, 3, 7, 16, 35];
// A missed one comes back in the same sitting.
var AGAIN = 2 * 60000;

function pick(list, value) { return list.indexOf(value) >= 0 ? value : list[0]; }
function styleOf(value) { return pick(STYLES, value); }
function groupOf(value) { return pick(GROUPS, value); }
function periodOf(value) { return PERIODS.indexOf(value) >= 0 ? value : 60; }
function styleLabel(id, language) {
    return {
        card: language.tr("Tarjeta", "Card"),
        review: language.tr("Repaso", "Review"),
        compact: language.tr("Compacta", "Compact"),
        list: language.tr("Lista del día", "List of the day"),
        gap: language.tr("Hueco", "Fill the gap")
    }[id] || id;
}
function groupLabel(id, language) {
    return {
        all: language.tr("Palabras y phrasal verbs", "Words and phrasal verbs"),
        word: language.tr("Solo palabras", "Only words"),
        phrasal: language.tr("Solo phrasal verbs", "Only phrasal verbs")
    }[id] || id;
}
function periodLabel(minutes, language) {
    if (!minutes) return language.tr("Solo a mano", "Only by hand");
    if (minutes < 60) return language.tr("Cada " + minutes + " min", "Every " + minutes + " min");
    if (minutes === 60) return language.tr("Cada hora", "Every hour");
    return minutes === 1440 ? language.tr("Cada día", "Every day") : language.tr("Cada " + minutes / 60 + " horas", "Every " + minutes / 60 + " hours");
}
function kindLabel(kind, language) { return kind === "phrasal" ? "Phrasal verb" : language.tr("Palabra", "Word"); }

// --------------------------------------------------------------------- notes
// Rows "word (/ipa/) = meaning, e.g. example" under the headings of the single
// words and the phrasal verbs. The pronunciation and the example may be missing.
function parse(text) {
    const entries = [], seen = {};
    let kind = "";
    for (const raw of String(text || "").split(/\r?\n/)) {
        const line = raw.trim();
        if (/^#/.test(line)) {
            kind = /phrasal/i.test(line) ? "phrasal" : /\bwords?\b/i.test(line) && /^##/.test(line) ? "word" : "";
            continue;
        }
        const row = kind && /^(.+?)(?:\s*\(\/([^\/]+)\/\))?\s*=\s*(.*)$/.exec(line);
        if (!row) continue;
        const cut = /(?:^|,|\s)\s*e\.g\.\s*/i.exec(row[3]);
        const meaning = (cut ? row[3].slice(0, cut.index) : row[3]).trim();
        const word = row[1].trim(), id = word.toLowerCase();
        if (!meaning || seen[id]) continue;
        seen[id] = true;
        const entry = {id: id, kind: kind, word: word, ipa: row[2] ? "/" + row[2] + "/" : "", meaning: meaning,
                       example: cut ? row[3].slice(cut.index + cut[0].length).trim() : ""};
        entry.parts = parts(entry);
        entries.push(entry);
    }
    return entries;
}
function escaped(text) { return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
// The example around the word: [before, word, after]; the word is "" when the
// example does not have it. "to swap out" is found in "I swapped out".
function parts(entry) {
    const words = entry.word.replace(/^to\s+/i, "").replace(/\s*(\.\.\.|…)$/, "").split(/\s+/);
    const whole = body => new RegExp("(^|[^A-Za-z])(" + body + ")(?![A-Za-z])", "i");
    const stem = escaped(words[0].replace(/[ey]$/i, "")) + "[a-z]{0,4}", rest = words.slice(1).map(escaped);
    const tries = [words.map(escaped).join("\\s+"), [stem].concat(rest).join("\\s+")];
    // The verb and its particle may have something in between.
    if (rest.length) tries.push(stem + "\\s+(?:\\S+\\s+){1,3}?" + rest.join("\\s+"));
    for (const body of tries) {
        const found = whole(body).exec(entry.example);
        if (!found) continue;
        const start = found.index + found[1].length;
        return [entry.example.slice(0, start), found[2], entry.example.slice(start + found[2].length)];
    }
    return [entry.example, "", ""];
}
// A meaning in one line: without its notes in parentheses when it is long, and
// with the first of its translations when it still is.
function brief(meaning, most) {
    if (meaning.length <= most) return meaning;
    const plain = meaning.replace(/\s*\([^)]*\)/g, "").trim() || meaning;
    return plain.length <= most ? plain : plain.split(" / ")[0];
}
function markup(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
function sentence(entry, color, hidden) {
    if (!entry) return "";
    const p = entry.parts;
    return markup(p[0]) + (p[1] ? hidden ? "______" : '<font color="' + color + '">' + markup(p[1]) + "</font>" : "") + markup(p[2]);
}
// The ones a style can use.
function pool(entries, group, style) {
    return entries.filter(entry => (group === "all" || entry.kind === group) && (style !== "gap" || entry.parts[1] !== ""));
}
function find(list, id) { return list.find(entry => entry.id === id) || null; }

// --------------------------------------------------------------------- state
function strings(value) { return Array.isArray(value) ? value.filter(id => typeof id === "string") : []; }
function restore(data) {
    const d = data && typeof data === "object" && !Array.isArray(data) ? data : {};
    const day = d.day && typeof d.day === "object" ? d.day : {}, done = d.done && typeof d.done === "object" ? d.done : {};
    const marks = {};
    if (d.marks && typeof d.marks === "object")
        for (const id of Object.keys(d.marks)) {
            const mark = d.marks[id];
            if (mark && Number.isInteger(mark.level) && mark.level >= 0 && mark.due > 0) marks[id] = {level: mark.level, due: mark.due};
        }
    const trail = strings(d.trail);
    return {
        trail: trail, at: Number.isInteger(d.at) && d.at >= 0 && d.at < trail.length ? d.at : Math.max(0, trail.length - 1),
        since: d.since > 0 ? d.since : 0, marks: marks, card: typeof d.card === "string" ? d.card : "",
        day: {date: typeof day.date === "string" ? day.date : "", ids: strings(day.ids), past: strings(day.past)},
        done: {date: typeof done.date === "string" ? done.date : "", count: Number.isInteger(done.count) ? done.count : 0}
    };
}
function any(list, random) { return list[Math.min(list.length - 1, Math.floor(random() * list.length))]; }
function change(state, patch) { return Object.assign({}, state, patch); }

// The words already seen, in order, are the trail: going back walks it, and no
// word comes twice until all have been in it.
function turn(state, list, steps, now, random) {
    if (!list.length) return state;
    let trail = state.trail.slice(), at = state.at;
    const usable = index => !!find(list, trail[index]);
    for (let i = Math.abs(steps); i > 0; --i) {
        let next = at + (steps < 0 ? -1 : 1);
        while (next >= 0 && next < trail.length && !usable(next)) next += steps < 0 ? -1 : 1;
        if (next < 0) break;
        if (next < trail.length) { at = next; continue; }
        let left = list.filter(entry => trail.indexOf(entry.id) < 0);
        if (!left.length) {
            const last = trail[at];
            left = list.filter(entry => entry.id !== last);
            if (!left.length) break;
            trail = trail.slice(at, at + 1);
        }
        trail.push(any(left, random).id);
        at = trail.length - 1;
    }
    return change(state, {trail: trail, at: at, since: now});
}
// Which card of the review comes next: one that is due, then a new one, then
// the one that is due the soonest.
function draw(state, list, now, random) {
    const others = list.filter(entry => entry.id !== state.card), from = others.length ? others : list;
    if (!from.length) return "";
    const due = entry => state.marks[entry.id] ? state.marks[entry.id].due : Infinity;
    const soonest = from.reduce((best, entry) => due(entry) < due(best) ? entry : best);
    if (due(soonest) <= now) return soonest.id;
    const fresh = from.filter(entry => !state.marks[entry.id]);
    return fresh.length ? any(fresh, random).id : soonest.id;
}
function mark(state, list, known, now, today, random) {
    if (!find(list, state.card)) return state;
    const level = known ? (state.marks[state.card] ? state.marks[state.card].level : 0) + 1 : 0;
    const due = known ? now + REST[Math.min(level, REST.length) - 1] * 86400000 : now + AGAIN;
    const next = change(state, {marks: Object.assign({}, state.marks, {[state.card]: {level: level, due: due}}),
                                done: {date: today, count: reviewed(state, today) + 1}});
    return change(next, {card: draw(next, list, now, random)});
}
function reviewed(state, today) { return state.done.date === today ? state.done.count : 0; }
// The words of a day; `renew` changes them.
function daily(state, list, today, renew, random) {
    const size = Math.min(DAILY, list.length), same = state.day.date === today && !renew;
    const ids = same ? state.day.ids.filter(id => find(list, id)).slice(0, size) : [];
    if (same && ids.length === size && ids.length === state.day.ids.length) return state;
    let past = same ? state.day.past : state.day.past.concat(state.day.ids);
    while (ids.length < size) {
        let left = list.filter(entry => ids.indexOf(entry.id) < 0 && past.indexOf(entry.id) < 0);
        if (!left.length) {
            past = same ? [] : state.day.ids.slice();
            left = list.filter(entry => ids.indexOf(entry.id) < 0 && past.indexOf(entry.id) < 0);
            if (!left.length) left = list.filter(entry => ids.indexOf(entry.id) < 0);
        }
        ids.push(any(left, random).id);
    }
    return change(state, {day: {date: today, ids: ids, past: past}});
}
// What the style needs, for the moment: a word that is still in the notes, and
// another one when its time is over.
function settle(state, list, style, period, now, today, random) {
    if (!list.length) return state;
    if (style === "review")
        return find(list, state.card) ? state : change(state, {card: draw(state, list, now, random)});
    if (style === "list")
        return daily(state, list, today, false, random);
    if (!find(list, state.trail[state.at]))
        return turn(change(state, {at: Math.max(0, state.trail.length - 1)}), list, 1, now, random);
    // A clock that went back starts the time again.
    if (state.since > now) return change(state, {since: now});
    return period && now - state.since >= period * 60000 ? turn(state, list, 1, now, random) : state;
}
