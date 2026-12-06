.pragma library

// Binary sizes: GiB from a gibibyte up, MiB below it, never an empty "0".
function size(bytes) {
    if (!Number.isFinite(bytes) || bytes < 0)
        return "—";
    const gib = bytes / 1073741824;
    if (gib >= 1000)
        return (gib / 1024).toFixed(2) + " TiB";
    if (gib >= 1)
        return gib.toFixed(1) + " GiB";
    const mib = bytes / 1048576;
    return (mib >= 100 ? Math.round(mib) : mib.toFixed(1)) + " MiB";
}

// Always GiB, for the headline disk figure the user asks about.
function gib(bytes) {
    return Number.isFinite(bytes) && bytes >= 0 ? (bytes / 1073741824).toFixed(1) + " GiB" : "—";
}

function percent(value) {
    return Number.isFinite(value) ? Math.round(value) + "%" : "—";
}

function ghz(hertz) {
    return Number.isFinite(hertz) && hertz > 0 ? (hertz / 1e9).toFixed(2) + " GHz" : "—";
}

function fraction(part, whole) {
    return Number.isFinite(part) && Number.isFinite(whole) && whole > 0 ? Math.max(0, Math.min(1, part / whole)) : -1;
}

function uptime(seconds) {
    if (!Number.isFinite(seconds) || seconds < 0)
        return "—";
    const days = Math.floor(seconds / 86400), hours = Math.floor(seconds % 86400 / 3600);
    const minutes = Math.floor(seconds % 3600 / 60);
    return (days > 0 ? days + "d " : "") + hours + "h " + minutes + "m";
}

// Fill colour for a usage bar: ordinary, busy, nearly exhausted.
function level(ratio) {
    return !(ratio >= 0) ? "normal" : ratio >= 0.9 ? "critical" : ratio >= 0.75 ? "warning" : "normal";
}
