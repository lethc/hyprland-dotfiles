.pragma library

// The strip of workspaces at the side of a monitor: which ones it shows, where each goes and how its
// windows are drawn.
var MODES = ["fixed", "auto", "off"];
var WIDTH = 150;
var GAP = 12;
var PLUS = 34;

// Fixed where there is room for it; on a small screen, or the one of a laptop, only when it is called.
function defaultMode(name, width) {
    return /^(eDP|LVDS|DSI)/.test(name) || width < 1600 ? "auto" : "fixed";
}
function mode(modes, name, width) {
    const chosen = modes && Object.prototype.hasOwnProperty.call(modes, name) ? modes[name] : "";
    return MODES.includes(chosen) ? chosen : defaultMode(name, width);
}

function before(a, b) {
    const an = /^[1-9][0-9]*$/.test(a), bn = /^[1-9][0-9]*$/.test(b);
    if (an && bn) return Number(a) - Number(b);
    if (an !== bn) return an ? -1 : 1;
    return a.localeCompare(b);
}
// entries: [{workspace, monitor, pinned}], one for each window. The workspaces of `monitor` with
// windows, but the one in sight. Special ones are not places to go to from here.
function stages(entries, monitor, active) {
    const names = [];
    for (const entry of entries) {
        const name = entry.workspace;
        if (name && !name.startsWith("special:") && !entry.pinned && entry.monitor === monitor && name !== active && !names.includes(name))
            names.push(name);
    }
    return names.sort(before);
}

// The next empty workspace of a monitor: the lowest number that opens there, or else a named one of its
// own. homeOf: {"1": "HDMI-A-1"}, from the rules of Hyprland; one of a monitor that is not connected
// opens anywhere. used: the names with windows or in sight.
function nextEmpty(used, homeOf, monitor, monitors) {
    const free = name => !used.includes(name);
    const home = name => monitors.includes(homeOf[name]) ? homeOf[name] : "";
    const numbers = Array.from({length: 10}, (_, i) => String(i + 1)).filter(free);
    const named = Object.keys(homeOf).filter(name => !/^[0-9]+$/.test(name) && !name.startsWith("special:") && free(name)).sort(before);
    return numbers.concat(named).find(name => home(name) === monitor) || numbers.find(name => !home(name)) || "";
}

// Equal cards, centred between `top` and `bottom`, and below them the button of a new workspace.
function layout(count, top, bottom, wanted, plus) {
    const room = Math.max(1, bottom - top - (plus ? PLUS : 0) - (count - (plus ? 0 : 1)) * GAP);
    const height = count ? Math.max(1, Math.min(wanted, Math.floor(room / count))) : 0;
    const total = count * height + (plus ? PLUS : 0) + Math.max(0, count - (plus ? 0 : 1)) * GAP;
    const first = Math.round(top + (bottom - top - total) / 2);
    const cards = Array.from({length: count}, (_, i) => ({y: first + i * (height + GAP), height: height}));
    return {cards: cards, plus: plus ? {y: first + count * (height + GAP), height: PLUS} : null};
}
// What is under a height of the strip: the index of a card, `cards.length` for the button, or -1. The
// gaps belong to the nearest, so that a window dropped between two always goes somewhere.
function hit(places, y) {
    const all = places.plus ? places.cards.concat(places.plus) : places.cards;
    return all.findIndex(place => y >= place.y - GAP / 2 && y < place.y + place.height + GAP / 2);
}

function contains(a, b) {
    return b.x >= a.x - 4 && b.y >= a.y - 4 && b.x + b.width <= a.x + a.width + 4 && b.y + b.height <= a.y + a.height + 4;
}
// Where each window is drawn in a box, the one in front first. They keep their places on the desktop
// while all can be seen; when one hides another they are a pile, each peeking out behind the next.
function previews(frames, width, height) {
    const list = frames.map(f => f && f.width > 0 && f.height > 0 ? f : {x: 0, y: 0, width: 16, height: 10});
    if (!list.length)
        return [];
    const covered = list.some((frame, i) => list.some((other, j) => j < i && contains(other, frame)))
        || frames.some(f => !f) && frames.length > 1;
    if (covered) {
        const step = Math.min(8, width / 6 / list.length);
        const w = width - step * (list.length - 1), h = height - step * (list.length - 1);
        return list.map((frame, i) => {
            const scale = Math.min(w / frame.width, h / frame.height);
            const fw = frame.width * scale, fh = frame.height * scale;
            return {x: (w - fw) / 2 + step * i, y: (h - fh) / 2 + step * (list.length - 1 - i), width: fw, height: fh};
        });
    }
    const left = Math.min(...list.map(f => f.x)), top = Math.min(...list.map(f => f.y));
    const right = Math.max(...list.map(f => f.x + f.width)), bottom = Math.max(...list.map(f => f.y + f.height));
    const scale = Math.min(width / (right - left), height / (bottom - top));
    const dx = (width - (right - left) * scale) / 2, dy = (height - (bottom - top) * scale) / 2;
    return list.map(f => ({x: dx + (f.x - left) * scale, y: dy + (f.y - top) * scale, width: f.width * scale, height: f.height * scale}));
}

// The matrix, by rows, that turns a picture around the vertical line through its centre: with a positive
// angle the left side comes closer. A Rotation looks from so far away that something this small would
// only get narrower.
function tilt(angle, cx, cy) {
    const cos = Math.cos(angle * Math.PI / 180), k = Math.sin(angle * Math.PI / 180) / 320;
    return [cos + cx * k, 0, 0, cx - cx * cos - cx * cx * k,
        cy * k, 1, 0, -cy * cx * k,
        0, 0, 1, 0,
        k, 0, 0, 1 - cx * k];
}

// A workspace as Hyprland's Lua selects it.
function selector(name) {
    return /^[1-9][0-9]*$/.test(name) ? String(Number(name)) : JSON.stringify("name:" + name);
}
function valid(name) {
    return typeof name === "string" && name.length > 0 && name.length <= 200 && !name.startsWith("special:") && !/[\u0000-\u001f]/.test(name);
}
function goCode(monitor, special, name) {
    return "hl.dispatch(hl.dsp.focus({monitor=" + JSON.stringify(monitor) + "})); "
        + (special ? "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(special.replace(/^special:/, "")) + ")); " : "")
        + "hl.dispatch(hl.dsp.focus({workspace=" + selector(name) + "}))";
}
function sendCode(window, name) {
    if (!window || !/^0x[0-9a-fA-F]+$/.test(window.address) || !valid(name))
        return "return ''";
    return 'return require("config.stage_strip").send({address=' + JSON.stringify(window.address) + ",pid=" + Number(window.expectedPid)
        + ",stable=" + Number(window.stableId) + ",workspace=" + selector(name) + "})";
}
// spaces: {monitor: [left, right]}
function spaceCode(spaces) {
    return 'return require("config.stage_strip").update({' + Object.keys(spaces).sort()
        .map(name => "[" + JSON.stringify(name) + "]={" + spaces[name].map(Number).join(",") + "}").join(",") + "})";
}
