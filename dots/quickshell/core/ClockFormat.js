.pragma library

function settings(snapshot) {
    const s = snapshot || {};
    return {
        clockShowWeekday: s.clockShowWeekday !== false,
        clockShowDate: s.clockShowDate !== false,
        clockShowYear: s.clockShowYear === true,
        clockShowTime: s.clockShowTime !== false,
        clockShowSeconds: s.clockShowSeconds === true,
        clockShowPeriod: s.clockShowPeriod !== false,
        clock24Hour: s.clock24Hour === true,
        clockWeekdayStyle: s.clockWeekdayStyle === "long" ? "long" : "short",
        clockDateFormat: ["dmy", "mdy"].includes(s.clockDateFormat) ? s.clockDateFormat : "text",
        clockOrder: s.clockOrder === "time-date" ? "time-date" : "date-time"
    };
}
function pattern(options) {
    const s = settings(options);
    let date = [];
    if (s.clockShowWeekday) date.push(s.clockWeekdayStyle === "short" ? "ddd" : "dddd");
    if (s.clockShowDate) {
        const format = s.clockDateFormat === "dmy" ? "dd/MM" : s.clockDateFormat === "mdy" ? "MM/dd" : "d MMM";
        date.push(format + (s.clockShowYear ? (s.clockDateFormat === "text" ? " yyyy" : "/yyyy") : ""));
    }
    let time = s.clockShowTime ? (s.clock24Hour ? "HH:mm" : "h:mm") : "";
    if (time && s.clockShowSeconds) time += ":ss";
    if (time && !s.clock24Hour) time += s.clockShowPeriod ? " AP" : " ap";
    // Qt's AP/ap token switches h to 12-hour time. Remove the period only after formatting.
    const parts = s.clockOrder === "time-date" ? [time, date.join(" ")] : [date.join(" "), time];
    return parts.filter(Boolean).join(" · ") || "dddd";
}
function format(date, locale, snapshot) {
    const s = settings(snapshot);
    let text = date.toLocaleString(locale, pattern(s));
    if (!s.clock24Hour && !s.clockShowPeriod) text = text.replace(/\s+(?:a\.?\s*m\.?|p\.?\s*m\.?)\b\.?/ig, "");
    return text;
}
// The day and the time apart, in the chosen order, for a clock that writes them differently.
function pieces(date, locale, snapshot) {
    const s = settings(snapshot);
    const time = s.clockShowTime ? format(date, locale, Object.assign({}, s, {clockShowWeekday: false, clockShowDate: false})) : "";
    const day = s.clockShowWeekday || s.clockShowDate ? format(date, locale, Object.assign({}, s, {clockShowTime: false})) : "";
    const both = [{text: day, time: false}, {text: time, time: true}];
    return (s.clockOrder === "time-date" ? both.reverse() : both).filter(piece => piece.text);
}
function validChange(snapshot, key, value) {
    const booleans = ["clockShowWeekday", "clockShowDate", "clockShowYear", "clockShowTime", "clockShowSeconds", "clockShowPeriod", "clock24Hour"];
    const enums = {clockWeekdayStyle: ["short", "long"], clockDateFormat: ["text", "dmy", "mdy"], clockOrder: ["date-time", "time-date"]};
    if (booleans.includes(key) ? typeof value !== "boolean" : !Object.prototype.hasOwnProperty.call(enums, key) || !enums[key].includes(value)) return null;
    const next = Object.assign({}, snapshot, {[key]: value});
    const s = settings(next);
    return s.clockShowWeekday || s.clockShowDate || s.clockShowTime ? next : null;
}

// What Settings offers: each part of the clock is one choice, hidden included, over the same
// saved keys.
var choices = {
    weekday: {short: {clockShowWeekday: true, clockWeekdayStyle: "short"}, long: {clockShowWeekday: true, clockWeekdayStyle: "long"}, none: {clockShowWeekday: false}},
    date: {text: {clockShowDate: true, clockDateFormat: "text"}, dmy: {clockShowDate: true, clockDateFormat: "dmy"}, mdy: {clockShowDate: true, clockDateFormat: "mdy"}, none: {clockShowDate: false}},
    time: {"12h": {clockShowTime: true, clock24Hour: false, clockShowPeriod: true}, "12h-plain": {clockShowTime: true, clock24Hour: false, clockShowPeriod: false},
        "24h": {clockShowTime: true, clock24Hour: true}, none: {clockShowTime: false}}
};
function chosen(snapshot, part) {
    const s = settings(snapshot);
    return Object.keys(choices[part]).find(value => Object.keys(choices[part][value]).every(key => s[key] === choices[part][value][key]));
}
// The snapshot with that choice, or null when it is unknown or would leave the clock empty.
function choose(snapshot, part, value) {
    const own = (object, key) => Object.prototype.hasOwnProperty.call(object, key);
    if (!own(choices, part) || !own(choices[part], value)) return null;
    const patch = choices[part][value];
    return Object.keys(patch).reduce((next, key) => next && validChange(next, key, patch[key]), snapshot || {});
}
function changed(snapshot) {
    const s = settings(snapshot), d = settings({});
    return Object.keys(d).some(key => s[key] !== d[key]);
}
function restored(snapshot) {
    const next = Object.assign({}, snapshot);
    Object.keys(settings({})).forEach(key => delete next[key]);
    return next;
}

// Deepin splits the existing clock preferences across two compact lines.
function deepinLines(date,locale,snapshot) {
    const raw=Object.assign({clockShowWeekday:false,clockShowYear:true,clockDateFormat:"dmy",clockOrder:"time-date"},snapshot || {});
    const s=settings(raw);
    const time=s.clockShowTime?format(date,locale,Object.assign({},s,{clockShowWeekday:false,clockShowDate:false})):"";
    const day=s.clockShowWeekday || s.clockShowDate?format(date,locale,Object.assign({},s,{clockShowTime:false})):"";
    return (s.clockOrder==="time-date"?[time,day]:[day,time]).filter(Boolean);
}
