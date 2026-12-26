.pragma library
// What the countdown widget's styles share: choices, wording, icons and colours.

var STYLES = ["list", "card", "mosaic", "rings", "timeline", "number"];
var SIZES = {small: .85, normal: 1, large: 1.25};
var MARGIN = 16;

function styleOf(value) { return STYLES.indexOf(value) >= 0 ? value : STYLES[0]; }
function sizeOf(value) { return Object.keys(SIZES).indexOf(value) >= 0 ? value : "normal"; }
function styleLabel(id, language) {
    return {
        list: language.tr("Lista", "List"),
        card: language.tr("Tarjeta única", "Single card"),
        mosaic: language.tr("Mosaico", "Mosaic"),
        rings: language.tr("Anillos", "Rings"),
        timeline: language.tr("Línea de tiempo", "Timeline"),
        number: language.tr("Número suelto", "Plain number")
    }[id] || id;
}
function sizeLabel(id, language) {
    return {small: language.tr("Pequeño", "Small"), normal: language.tr("Normal", "Normal"), large: language.tr("Grande", "Large")}[id] || id;
}
function choices(ids, label, language) {
    return ids.map(id => ({value: id, label: label(id, language)}));
}

// ---------------------------------------------------------------- position
// Saved as the share of the free space on each side, so the widget keeps its
// corner when its size, its style or the monitor changes.
function place(share, size, area) {
    const free = area - size - 2 * MARGIN;
    return Math.round(free <= 0 ? Math.max(0, (area - size) / 2) : MARGIN + Math.max(0, Math.min(1, share)) * free);
}
function shareOf(at, size, area) {
    const free = area - size - 2 * MARGIN;
    return free <= 0 ? 0 : Math.max(0, Math.min(1, (at - MARGIN) / free));
}
function positionOf(value) {
    const ok = Array.isArray(value) && value.length === 2 && value.every(n => typeof n === "number" && n >= 0 && n <= 1);
    return ok ? value : [1, 0];
}

// ----------------------------------------------------------------- wording
function count(item, language) {
    return !item ? "" : item.days === 0 ? language.tr("Hoy", "Today") : String(Math.abs(item.days));
}
function dayWord(item, language) {
    return Math.abs(item.days) === 1 ? language.tr("día", "day") : language.tr("días", "days");
}
// "1 día", "Hoy" or "hace 3 días".
function remaining(item, language) {
    if (item.days === 0) return language.tr("Hoy", "Today");
    const text = Math.abs(item.days) + " " + dayWord(item, language);
    return item.days > 0 ? text : language.tr("hace " + text, text + " ago");
}
function dayText(item, language, long) {
    const p = String(item.date).split("-").map(Number);
    const near = Math.abs(item.days) < 365;
    const format = long ? (near ? language.tr("dddd d 'de' MMMM", "dddd d MMMM") : language.tr("d 'de' MMMM 'de' yyyy", "d MMMM yyyy")) : near ? "ddd d MMM" : "d MMM yyyy";
    return new Date(p[0], p[1] - 1, p[2]).toLocaleDateString(language.locale, format).replace(/\./g, "");
}
// The line under a big number: "días · sáb 26 dic".
function caption(item, language) {
    if (!item) return "";
    const day = dayText(item, language, false);
    if (item.days === 0) return day;
    return dayWord(item, language) + (item.days > 0 ? " · " : language.tr(" desde el ", " since ")) + day;
}
// Long counts get smaller digits instead of a wider card.
function digits(size, text) {
    return Math.round(size * (text.length <= 3 ? 1 : text.length === 4 ? .8 : .8 * 4 / text.length));
}

// -------------------------------------------------------------- appearance
// TickTick only sends the name of its drawing: the closest Material symbol.
var ICONS = [
    [/new_?year|party|celebrat|carnival|spring_festival/, "celebration"],
    [/birth|cake/, "cake"],
    [/christmas|xmas/, "park"],
    [/halloween/, "skull"],
    [/anniver|love|valentine|wedding|heart|qixi/, "favorite"],
    [/flag|goal|target/, "flag"],
    [/exam|school|study|graduat|college|gaokao/, "school"],
    [/travel|trip|flight|plane|vacation/, "flight"],
    [/baby|child|pregnan/, "child_care"],
    [/pay|salary|money|bill/, "payments"],
    [/work|labou?r|job/, "work"],
    [/pet|cat|dog/, "pets"],
    [/movie|film/, "movie"],
    [/music|concert/, "music_note"],
    [/sport|run|marathon|gym/, "directions_run"],
    [/house|home|move/, "home"],
    [/thanks|gift/, "redeem"],
    // The solar terms: summer, winter, spring and autumn.
    [/lixia|xiazhi|xiaoshu|dashu|summer|sun/, "sunny"],
    [/lidong|dongzhi|xiaohan|dahan|snow|winter/, "ac_unit"],
    [/lichun|chunfen|qingming|spring/, "local_florist"],
    [/liqiu|qiufen|autumn|fall/, "eco"]
];
function icon(item) {
    const name = String(item && item.icon || "").toLowerCase().replace(/^countdown_/, "");
    const match = ICONS.find(entry => entry[0].test(name));
    return match ? match[1] : "hourglass_top";
}

function rgb(hex) {
    const m = /^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex || "");
    return m ? m.slice(1).map(part => parseInt(part, 16) / 255) : null;
}
function luminance(c) {
    const l = c.map(v => v <= .03928 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4));
    return .2126 * l[0] + .7152 * l[1] + .0722 * l[2];
}
function hex(c) { return "#" + c.map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join(""); }
// Lightens or darkens a colour until its luminance is at least / at most
// `limit`. The hue and the saturation stay, so a pale blue becomes a deep blue
// and not a grey one.
function towards(c, white, limit) {
    const max = Math.max(c[0], c[1], c[2]), min = Math.min(c[0], c[1], c[2]);
    const from = (max + min) / 2, spread = max - min;
    const saturation = spread ? spread / (1 - Math.abs(2 * from - 1)) : 0;
    const unit = c.map(v => spread ? (v - from) / spread : 0);
    let result = c;
    for (let step = 1; step <= 60 && (white ? luminance(result) < limit : luminance(result) > limit); ++step) {
        const l = white ? from + (1 - from) * step / 60 : from * (1 - step / 60);
        const chroma = (1 - Math.abs(2 * l - 1)) * saturation;
        result = unit.map(v => Math.max(0, Math.min(1, l + v * chroma)));
    }
    return result;
}
// The countdown's colour as text or a mark over a light or a dark card
// (at least 4.5:1 against a plain one).
function ink(item, light, fallback) {
    const c = rgb(item && item.color);
    return c ? hex(towards(c, !light, light ? .15 : .30)) : fallback;
}
// Text over a tile filled with the countdown's own colour.
function tileInk(color) {
    const c = rgb(color);
    if (!c) return "#ffffff";
    const l = luminance(c);
    return l > .22 ? hex(towards(c, false, Math.max(0, (l + .05) / 6 - .05))) : "#ffffff";
}
