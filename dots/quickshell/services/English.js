.pragma library
// The vocabulary widget of the desktop: how the notes are read and which word
// comes next. Everything here is pure; EnglishState keeps the state.

// The card is also the review and the gap: see `face`.
var STYLES = ["card", "compact", "list"];
var GROUPS = ["all", "word", "phrasal"];
// Minutes each word stays; 0 leaves it until it is changed by hand.
var PERIODS = [15, 30, 60, 180, 1440, 0];
var DAILY = 3;
// New cards a day in the review.
var FRESH = [0, 3, 5, 10, 15, 20];

function pick(list, value) { return list.indexOf(value) >= 0 ? value : list[0]; }
function styleOf(value) { return pick(STYLES, value); }
function groupOf(value) { return pick(GROUPS, value); }
function periodOf(value) { return PERIODS.indexOf(value) >= 0 ? value : 60; }
function styleLabel(id, language) {
    return {
        card: language.tr("Tarjeta", "Card"),
        compact: language.tr("Compacta", "Compact"),
        list: language.tr("Lista del día", "List of the day")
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
// A phrasal verb may also say so before its meaning: "[phr v] meaning".
function parse(text) {
    const entries = [], seen = {};
    let kind = "";
    for (const raw of String(text || "").split(/\r?\n/)) {
        const line = raw.trim();
        if (/^#/.test(line)) {
            kind = !/^##/.test(line) ? "" : /phrasal/i.test(line) ? "phrasal" : /\b(words?|palabras?|vocabulary|vocabulario)\b/i.test(line) ? "word" : "";
            continue;
        }
        const row = kind && /^(.+?)(?:\s*\(\/([^\/]+)\/\))?\s*=\s*(.*)$/.exec(line);
        if (!row) continue;
        const cut = /(?:^|,|\s)\s*e\.g\.\s*/i.exec(row[3]);
        const meaning = (cut ? row[3].slice(0, cut.index) : row[3]).trim();
        const word = row[1].trim(), id = word.toLowerCase();
        if (!meaning || seen[id]) continue;
        seen[id] = true;
        const entry = {id: id, kind: /^\[phr v\]/i.test(meaning) ? "phrasal" : kind, word: word, ipa: row[2] ? "/" + row[2] + "/" : "", meaning: meaning,
                       example: cut ? row[3].slice(cut.index + cut[0].length).trim() : ""};
        entry.parts = parts(entry);
        entry.example = entry.parts.join("");
        entries.push(entry);
    }
    return entries;
}
function escaped(text) { return text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
// The example around the word: [before, word, after]; the word is "" when the
// example does not have it. "to swap out" is found in "I swapped out". The note
// may mark it, as in "it ==brought== his power ==down==": then there are as many
// pieces as needed, and the odd ones are always the word.
var LETTER = "A-Za-z\\u00C0-\\u024F";
function parts(entry) {
    const marked = entry.example.split(/==([^\s=](?:[^=]*[^\s=])?)==/);
    if (marked.length > 1) return marked;
    const words = entry.word.replace(/^to\s+/i, "").replace(/\s*(\.\.\.|…)$/, "").split(/\s+/);
    const whole = body => new RegExp("(^|[^" + LETTER + "])(" + body + ")(?![" + LETTER + "])", "i");
    const stem = escaped(words[0].replace(/[ey]$/i, "")) + "[" + LETTER + "]{0,4}", rest = words.slice(1).map(escaped);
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
// with the first of its translations when it still is. `fits` tells whether a
// text does, or is how many letters do.
function brief(meaning, fits) {
    const good = typeof fits === "function" ? fits : text => text.length <= fits;
    if (good(meaning)) return meaning;
    const plain = meaning.replace(/\s*\([^)]*\)/g, "").trim() || meaning;
    return good(plain) ? plain : plain.split(" / ")[0];
}
// A definition, that not even so fits in a line and takes several.
function long(meaning, fits) { return !fits(brief(meaning, fits)); }
function markup(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
function sentence(entry, color, hidden) {
    if (!entry) return "";
    return entry.parts.map((part, i) => i % 2 === 0 || !part ? markup(part) : hidden ? GAP : '<font color="' + color + '">' + markup(part) + "</font>").join("");
}
var GAP = "______";
// How many lines the text takes in a width; `measure` tells that of a text.
function lines(text, width, measure) {
    let count = 1, line = "";
    for (const word of text.split(/\s+/)) {
        const longer = line ? line + " " + word : word;
        if (line && measure(longer) > width) ++count;
        line = line && measure(longer) > width ? word : longer;
    }
    return count;
}
// The pieces of an example that are shown when it does not fit whole: the
// sentence of the word or, if it is still long, what is around it, with "…"
// where it was cut. The same with the word as without it, so `fits` is asked
// for both. An example without its word is left as it is.
function excerpt(parts, fits) {
    const good = parts => fits(parts.join("")) && fits(parts.map((part, i) => i % 2 ? GAP : part).join(""));
    if (!parts[1] || good(parts)) return parts;
    const text = parts.join(""), start = parts[0].length, end = text.length - parts[parts.length - 1].length;
    let first = 0, last = text.length, match;
    const cut = (from, to, dots) => {
        const some = parts.slice();
        some[0] = (dots && /\S/.test(text.slice(first, from)) ? "…" : "") + parts[0].slice(from);
        some[some.length - 1] = text.slice(end, to) + (dots && /\S/.test(text.slice(to, last)) ? "…" : "");
        return some;
    };
    // Sentences end with their point; the turns of a dialogue and what is
    // between parentheses stand apart too.
    const limits = /[.!?…]["'”’»)]*\s+|\s*\|\s+|\s+(?=\()|\)\s*/g;
    while ((match = limits.exec(text))) {
        const mark = /^[.!?…)]/.test(match[0]) ? match[0].trim().length : 0;
        if (match.index + match[0].length <= start) first = match.index + match[0].length;
        else if (match.index >= end) { last = match.index + mark; break; }
        if (!match[0]) ++limits.lastIndex;
    }
    if (good(cut(first, last, true))) return cut(first, last, true);
    // Around the word: a little before, its clause, what follows, and more
    // from before if there is still room.
    const before = [], after = [];
    text.slice(first, start).replace(/\S+/g, (word, at) => { before.unshift(first + at); });
    text.slice(end, last).replace(/\S+/g, (word, at) => { after.push(end + at + word.length); });
    let from = before.length && !/\s/.test(text[start - 1]) ? before.shift() : start;
    let to = after.length && !/\s/.test(text[end]) ? after.shift() : end;
    const grow = (places, more, back) => {
        while (places.length && more(places[0])) {
            const next = places[0];
            if (!good(back ? cut(next, to, true) : cut(from, next, true))) return;
            places.shift();
            if (back) from = next; else to = next;
        }
    };
    const clause = at => !/[,;:—]\s*$/.test(text.slice(first, at));
    const near = before[0] ?? from;
    grow(before, at => at >= near && clause(from), true);
    grow(after, at => clause(to), false);
    grow(before, at => clause(from), true);
    grow(after, at => true, false);
    // A word or two of another clause would say nothing.
    const kept = from;
    grow(before, at => true, true);
    if (from < kept && text.slice(from, kept).trim().split(/\s+/).length < 3) from = kept;
    return cut(from, to, true);
}
function pool(entries, group) { return entries.filter(entry => group === "all" || entry.kind === group); }
function find(list, id) { return list.find(entry => entry.id === id) || null; }

// -------------------------------------------------------------------- review
// A card of the `flashcards` program, as a word of the notes.
function fromCard(card) {
    if (!card) return null;
    const entry = {id: card.id, kind: card.kind, word: card.front, ipa: card.ipa || "", meaning: card.back, example: card.example || ""};
    entry.parts = card.parts?.length > 1 ? card.parts : parts(entry);
    return entry;
}
// What the card shows. `mode` is how the program wants the pending word ("read"
// the first time, "recall", "gap", or "" with nothing pending), and `chosen`
// what the user asked for instead: "card", "recall", "gap" or "".
//   read    a new word, whole
//   recall  the word, to remember its meaning
//   gap     its example without it, to remember the word
//   browse  the words already known, one by one
//   done    nothing pending
function face(mode, chosen, gapable, browsable) {
    if (chosen === "card" && browsable && mode !== "read") return "browse";
    if (!mode) return browsable && chosen !== "recall" ? "browse" : "done";
    if (gapable && (chosen === "gap" || mode === "gap" && chosen !== "recall")) return "gap";
    return mode === "read" && chosen !== "recall" ? "read" : "recall";
}
// The button of each face.
function tabOf(face) { return {read: "card", browse: "card", gap: "gap"}[face] || "recall"; }
function left(counts) { return counts ? counts.learning + counts.due + counts.new : 0; }
function ratingLabel(rating, language) {
    return [language.tr("Otra vez", "Again"), language.tr("Difícil", "Hard"), language.tr("Bien", "Good"), language.tr("Fácil", "Easy")][rating - 1] || "";
}
function decimal(value, language) { return String(Math.round(value * 10) / 10).replace(".", language.tr(",", ".")); }
// How long until the card comes back, short enough for a button.
function waitLabel(choice, language) {
    if (!choice.days) return choice.minutes + " min";
    if (choice.days < 60) return language.tr(choice.days + " d", choice.days + "d");
    if (choice.days < 365) return language.tr(Math.round(choice.days / 30.4) + " meses", Math.round(choice.days / 30.4) + " mo");
    const years = decimal(choice.days / 365, language);
    return language.tr(years + (years === "1" ? " año" : " años"), years + "y");
}
// When there will be something to study again. It speaks of the words to come,
// as it may be under one that is only being looked through.
function wakeLabel(wake, now, language) {
    if (!wake) return "";
    const minutes = Math.max(1, Math.ceil((wake - now) / 60000));
    if (minutes < 60) return language.tr("Más palabras en " + minutes + " min", "More words in " + minutes + " min");
    const day = time => { const d = new Date(time); return Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000); };
    const days = day(wake) - day(now);
    if (days < 1) return language.tr("Más palabras en " + Math.round(minutes / 60) + " h", "More words in " + Math.round(minutes / 60) + " h");
    return days === 1 ? language.tr("Más palabras mañana", "More words tomorrow") : language.tr("Más palabras en " + days + " días", "More words in " + days + " days");
}

// --------------------------------------------------------------------- state
function strings(value) { return Array.isArray(value) ? value.filter(id => typeof id === "string") : []; }
function restore(data) {
    const d = data && typeof data === "object" && !Array.isArray(data) ? data : {};
    const day = d.day && typeof d.day === "object" ? d.day : {};
    const trail = strings(d.trail);
    return {
        trail: trail, at: Number.isInteger(d.at) && d.at >= 0 && d.at < trail.length ? d.at : Math.max(0, trail.length - 1),
        since: d.since > 0 ? d.since : 0,
        day: {date: typeof day.date === "string" ? day.date : "", ids: strings(day.ids), past: strings(day.past)}
    };
}
// Each note has its own words, so also its own state: {note: state}. Before
// there was only one, of the note in use.
function restoreNotes(data, note) {
    const notes = data && typeof data === "object" ? data.notes : null, all = {};
    if (!notes || typeof notes !== "object") return {[note]: restore(data)};
    for (const key in notes) all[key] = restore(notes[key]);
    return all;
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
    if (style === "list")
        return daily(state, list, today, false, random);
    if (!find(list, state.trail[state.at]))
        return turn(change(state, {at: Math.max(0, state.trail.length - 1)}), list, 1, now, random);
    // A clock that went back starts the time again.
    if (state.since > now) return change(state, {since: now});
    return period && now - state.since >= period * 60000 ? turn(state, list, 1, now, random) : state;
}
