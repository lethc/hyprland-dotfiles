.pragma library

// Search, skin tones and recents for the emoji picker. Pure functions: the
// data comes from assets/emoji.json (scripts/build-emoji-data.py).

function normalize(text) {
    return String(text).toLocaleLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
}

// Adds the lowercase, accent-free search tokens to every emoji, once.
function prepare(data) {
    const emojis = (data.emojis || []).map((entry, order) => {
        const tokens = [];
        for (const phrase of [entry.n].concat(entry.es || [], entry.k || []))
            for (const word of normalize(phrase).split(/[\s_-]+/))
                if (word) tokens.push(word);
        return Object.assign({}, entry, {order: order, tokens: tokens});
    });
    return {groups: data.groups || [], emojis: emojis};
}

// How well one query word matches an emoji: 0 exact, 1 prefix, 2 inside a word, 9 none.
function wordScore(tokens, word) {
    let best = 9;
    for (const token of tokens) {
        const score = token === word ? 0 : token.startsWith(word) ? 1 : token.includes(word) ? 2 : 9;
        if (score < best) best = score;
        if (best === 0) break;
    }
    return best;
}

// Emojis whose words contain every word typed (Spanish or English, accents
// ignored), best matches first and the picker's own order among equals.
function search(emojis, query) {
    const words = normalize(query).split(/\s+/).filter(Boolean);
    if (!words.length) return emojis;
    const scored = [];
    for (const entry of emojis) {
        let total = 0;
        for (const word of words) {
            const score = wordScore(entry.tokens, word);
            if (score === 9) { total = -1; break; }
            total += score;
        }
        if (total >= 0) scored.push({entry: entry, score: total});
    }
    scored.sort((a, b) => a.score - b.score || a.entry.order - b.entry.order);
    return scored.map(item => item.entry);
}

function inGroup(emojis, group) {
    return emojis.filter(entry => entry.g === group);
}

// `skin` 0 keeps the yellow default; 1–5 pick light to dark when the emoji has tones.
function withSkin(entry, skin) {
    return skin > 0 && entry.t && entry.t[skin - 1] ? entry.t[skin - 1] : entry.e;
}

function capitalise(text) {
    return text ? text.charAt(0).toLocaleUpperCase() + text.slice(1) : text;
}

// The title shown for an emoji: its CLDR name in English, or its Spanish words.
function title(entry, english) {
    if (english || !(entry.es || []).length) return capitalise(entry.n);
    return capitalise(entry.es.join(", "));
}

// Keywords shown under the title, in the other language than the title.
function subtitle(entry, english) {
    return english ? (entry.es || []).join(", ") : [entry.n].concat(entry.k || []).slice(0, 6).join(", ");
}

// Most recent first, once each, at most `limit`.
function pushRecent(recents, base, limit = 32) {
    return [base].concat((recents || []).filter(item => item !== base)).slice(0, limit);
}

function recentEntries(emojis, recents) {
    const byBase = {};
    for (const entry of emojis) byBase[entry.e] = entry;
    return (recents || []).map(base => byBase[base]).filter(Boolean);
}
