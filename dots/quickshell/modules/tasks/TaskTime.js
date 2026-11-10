.pragma library

// Accepts 24 h ("20:00", "8:05") and 12 h ("8:00 PM", "8pm", "8:30a.m.",
// "12 AM"). Returns "HH:MM" (24 h), "" for empty input, or null if invalid.
function parse(text) {
    const value = String(text || "").trim().toLowerCase();
    if (!value)
        return "";
    let match = /^(\d{1,2}):(\d{2})$/.exec(value);
    if (match) {
        const hour = Number(match[1]), minute = Number(match[2]);
        return hour < 24 && minute < 60 ? pad(hour) + ":" + pad(minute) : null;
    }
    match = /^(\d{1,2})(?::(\d{2}))?\s*([ap])\.?\s*m?\.?$/.exec(value);
    if (!match)
        return null;
    let hour = Number(match[1]);
    const minute = Number(match[2] || 0);
    if (hour < 1 || hour > 12 || minute > 59)
        return null;
    if (match[3] === "a")
        hour = hour === 12 ? 0 : hour;
    else
        hour = hour === 12 ? 12 : hour + 12;
    return pad(hour) + ":" + pad(minute);
}

function pad(n) {
    return (n < 10 ? "0" : "") + n;
}
