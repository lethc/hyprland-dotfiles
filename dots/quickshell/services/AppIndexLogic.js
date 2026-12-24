.pragma library
// The A–Z index of the launcher's Apps mode.

const OTHER = "#";
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("");

// The index letter of a name, ignoring case and accents ("Ñandú" → N);
// digits, symbols and other alphabets share "#".
function letter(name) {
    const first = String(name || "").trim().normalize("NFD").charAt(0).toUpperCase();
    return LETTERS.includes(first) ? first : OTHER;
}
function plain(name) {
    return String(name || "").trim().normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}
// By name, with the "#" group last. Compared without accents so that the
// names of one letter always stay together.
function sorted(apps) {
    const rank = value => value === OTHER ? LETTERS.length : LETTERS.indexOf(value);
    return apps.map(app => ({app: app, rank: rank(letter(app.name)), plain: plain(app.name)}))
        .sort((a, b) => a.rank - b.rank || (a.plain < b.plain ? -1 : a.plain > b.plain ? 1 : 0))
        .map(entry => entry.app);
}
// The letters some application starts with, in order and "#" last.
function letters(names) {
    const found = names.map(letter);
    return LETTERS.concat([OTHER]).filter(value => found.includes(value));
}
