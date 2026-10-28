.pragma library

function engine(entries, id) {
    return entries.find(item => item.value === id) || entries.find(item => item.value === "g") || entries[0] || null;
}
function filter(entries, query) {
    const words = query.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean);
    return entries.filter(item => words.every(word => (item.label + " " + item.value).toLocaleLowerCase().includes(word)));
}
function submission(entries, defaultId, chosenId, query) {
    const selected = engine(entries, chosenId || defaultId);
    if (!selected || !query.trim()) return null;
    return {engine: selected.value, query: query.trim()};
}
function validResponse(entries, value) {
    if (typeof value !== "string") return false;
    try {
        const data = JSON.parse(value);
        return typeof data.query === "string" && data.query.trim().length > 0
            && entries.some(item => item.value === data.engine);
    } catch (error) { return false; }
}
