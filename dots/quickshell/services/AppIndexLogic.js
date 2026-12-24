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
// Letters of the rail; "#" only when some application needs it.
function letters(names) {
    return names.some(name => letter(name) === OTHER) ? LETTERS.concat([OTHER]) : LETTERS.slice();
}
function present(names) {
    const found = {};
    for (const name of names) found[letter(name)] = (found[letter(name)] || 0) + 1;
    return found;
}
// The nearest letter that has applications: itself, the next ones, then back.
function nearest(all, found, wanted) {
    const at = all.indexOf(wanted);
    if (at < 0) return "";
    for (let i = at; i < all.length; i++) if (found[all[i]]) return all[i];
    for (let i = at - 1; i >= 0; i--) if (found[all[i]]) return all[i];
    return "";
}
// The previous or next letter with applications, for the wheel.
function step(all, found, current, delta) {
    const usable = all.filter(l => found[l]);
    if (!usable.length) return "";
    const at = usable.indexOf(current);
    if (at < 0) return usable[0];
    return usable[Math.max(0, Math.min(usable.length - 1, at + delta))];
}
