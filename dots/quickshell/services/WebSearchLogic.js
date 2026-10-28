.pragma library

function normalize(text) {
    return String(text || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "")
        .toLocaleLowerCase().replace(/\s+/g, " ").trim();
}
function keywords(item) {
    return [item.value, item.label].concat(Array.isArray(item.aliases) ? item.aliases : [])
        .map(normalize).filter(Boolean);
}
function engine(entries, id) {
    return entries.find(item => item.value === id) || entries.find(item => item.value === "g") || entries[0] || null;
}
function subsequence(needle, text) {
    let position = 0;
    for (let i = 0; i < text.length && position < needle.length; ++i)
        if (text[i] === needle[position]) ++position;
    return position === needle.length;
}
function matchScore(item, query) {
    const code = normalize(item.value), names = keywords(item);
    if (code === query) return 0;
    if (names.some(name => name === query)) return 1;
    if (code.startsWith(query)) return 2;
    if (names.some(name => name.startsWith(query))) return 3;
    if (query.length >= 2 && names.some(name => name.includes(query))) return 4;
    if (query.length >= 3 && !query.includes(" ") && names.some(name => subsequence(query, name))) return 5;
    return -1;
}
function filter(entries, query) {
    const text = normalize(query);
    if (!text) return entries.slice();
    return entries.map((item, index) => ({item: item, index: index, score: matchScore(item, text)}))
        .filter(match => match.score >= 0)
        .sort((a, b) => a.score - b.score || a.index - b.index)
        .map(match => match.item);
}
// A complete keyword must end at whitespace. Prefer the longest exact name
// when pasted, and never remove a similar-looking prefix from ordinary text.
function keywordPrefix(entries, text) {
    const source = text.replace(/^\s+/, "");
    const spaces = /\s+/g;
    let match, result = null;
    while ((match = spaces.exec(source)) !== null) {
        const prefix = normalize(source.slice(0, match.index));
        const selected = entries.find(item => normalize(item.value) === prefix)
            || entries.find(item => keywords(item).includes(prefix));
        if (selected) result = {engine: selected.value, query: source.slice(match.index + match[0].length)};
    }
    return result;
}
function intent(entries, defaultId, chosenId, query) {
    const text = query.trim();
    if (chosenId) {
        const chosen = engine(entries, chosenId);
        return {kind: text && chosen ? "search" : "empty", engine: chosen?.value || "", query: text};
    }
    const prefix = keywordPrefix(entries, query);
    if (prefix) return {kind: prefix.query.trim() ? "search" : "engine", engine: prefix.engine, query: prefix.query.trim()};
    const matches = text ? filter(entries, text) : [];
    if (matches.length) return {kind: "engine", engine: matches[0].value, query: ""};
    const fallback = engine(entries, defaultId);
    return {kind: text && fallback ? "search" : "empty", engine: fallback?.value || "", query: text};
}
function submission(entries, defaultId, chosenId, query) {
    const result = intent(entries, defaultId, chosenId, query);
    return result.kind === "search" ? {engine: result.engine, query: result.query} : null;
}
function validResponse(entries, value) {
    if (typeof value !== "string") return false;
    try {
        const data = JSON.parse(value);
        return typeof data.query === "string" && data.query.trim().length > 0
            && entries.some(item => item.value === data.engine);
    } catch (error) { return false; }
}
