.pragma library

function label(timestamp, now, english) {
    if (!Number.isFinite(timestamp) || timestamp <= 0 || !Number.isFinite(now)) return "";
    const seconds = Math.max(0, Math.floor((now - timestamp) / 1000));
    if (seconds < 60) return english ? "now" : "ahora";
    const value = seconds < 3600 ? Math.floor(seconds / 60) : seconds < 86400 ? Math.floor(seconds / 3600) : Math.floor(seconds / 86400);
    const unit = seconds < 3600 ? (english ? "m" : "min") : seconds < 86400 ? "h" : "d";
    return english ? value + unit + " ago" : "hace " + value + " " + unit;
}
