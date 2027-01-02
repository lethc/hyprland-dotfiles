.pragma library

// The geometry of what is being captured, in the coordinates of its monitor.

const EDGES = ["nw", "n", "ne", "e", "se", "s", "sw", "w"];

function between(a, b) {
    return {x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), width: Math.abs(a.x - b.x), height: Math.abs(a.y - b.y)};
}
function contains(box, x, y) {
    return !!box && x >= box.x && y >= box.y && x < box.x + box.width && y < box.y + box.height;
}
// Whole pixels of the picture, inside the monitor: half a pixel would blur every line in it.
function snap(box, width, height, ratio) {
    const round = value => Math.round(value * (ratio || 1)) / (ratio || 1);
    const left = Math.max(0, Math.min(width, round(box.x))), top = Math.max(0, Math.min(height, round(box.y)));
    return {
        x: left,
        y: top,
        width: Math.max(0, Math.min(width, round(box.x + box.width)) - left),
        height: Math.max(0, Math.min(height, round(box.y + box.height)) - top)
    };
}
function handles(box) {
    return EDGES.map(edge => ({
        key: edge,
        x: box.x + box.width * (edge.includes("w") ? 0 : edge.includes("e") ? 1 : .5),
        y: box.y + box.height * (edge.includes("n") ? 0 : edge.includes("s") ? 1 : .5)
    }));
}
// The handle under the pointer, or the edge between two of them when `edges`.
function handleAt(box, x, y, reach, edges) {
    for (const handle of handles(box)) {
        if (Math.abs(handle.x - x) <= reach && Math.abs(handle.y - y) <= reach)
            return handle.key;
    }
    if (!edges || x < box.x - reach || x > box.x + box.width + reach || y < box.y - reach || y > box.y + box.height + reach)
        return "";
    return Math.abs(y - box.y) <= reach ? "n" : Math.abs(y - box.y - box.height) <= reach ? "s"
        : Math.abs(x - box.x) <= reach ? "w" : Math.abs(x - box.x - box.width) <= reach ? "e" : "";
}
// The box with one of its edges taken to a point; past the opposite edge it turns over.
function resize(box, edge, x, y, square) {
    let left = box.x, top = box.y, right = box.x + box.width, bottom = box.y + box.height;
    if (edge.includes("w")) left = x;
    if (edge.includes("e")) right = x;
    if (edge.includes("n")) top = y;
    if (edge.includes("s")) bottom = y;
    if (square && edge.length === 2) {
        const side = Math.max(Math.abs(right - left), Math.abs(bottom - top));
        if (edge.includes("w")) left = right - side * Math.sign(right - left || 1);
        else right = left + side * Math.sign(right - left || 1);
        if (edge.includes("n")) top = bottom - side * Math.sign(bottom - top || 1);
        else bottom = top + side * Math.sign(bottom - top || 1);
    }
    return between({x: left, y: top}, {x: right, y: bottom});
}
function move(box, dx, dy, width, height) {
    return Object.assign({}, box, {
        x: Math.max(0, Math.min(width - box.width, box.x + dx)),
        y: Math.max(0, Math.min(height - box.height, box.y + dy))
    });
}
// The windows under the pointer, from the highest to the lowest.
function windowsAt(windows, x, y) {
    return (windows || []).filter(window => contains(window, x, y)).reverse();
}
// The windows of a monitor in its own coordinates, cut where they leave it.
function localWindows(windows, screen) {
    const local = [];
    for (const window of windows || []) {
        const left = Math.max(0, window.x - screen.x), top = Math.max(0, window.y - screen.y);
        const right = Math.min(screen.width, window.x + window.width - screen.x), bottom = Math.min(screen.height, window.y + window.height - screen.y);
        if (right - left > 1 && bottom - top > 1)
            local.push(Object.assign({}, window, {x: left, y: top, width: right - left, height: bottom - top,
                whole: {x: window.x - screen.x, y: window.y - screen.y, width: window.width, height: window.height}}));
    }
    return local;
}
// What to scroll for a choice: the highest window in its middle, and the part of it that is inside.
function scrollable(windows, box) {
    const window = windowsAt(windows, box.x + box.width / 2, box.y + box.height / 2)[0];
    if (!window)
        return null;
    const left = Math.max(box.x, window.x), top = Math.max(box.y, window.y);
    const inside = {x: left, y: top, width: Math.min(box.x + box.width, window.x + window.width) - left, height: Math.min(box.y + box.height, window.y + window.height) - top};
    return inside.width >= 64 && inside.height >= 64 ? {window: window, box: inside} : null;
}
// Beside a box, at the side with more room; over its corner when there is none.
function sidePlace(box, panel, screen, gap) {
    const space = gap === undefined ? 12 : gap, right = screen.width - box.x - box.width, left = box.x;
    const y = Math.max(space, Math.min(screen.height - panel.height - space, box.y + box.height - panel.height));
    if (Math.max(left, right) >= panel.width + 2 * space)
        return {x: Math.round(right >= left ? box.x + box.width + space : box.x - panel.width - space), y: Math.round(y)};
    return {x: Math.round(box.x + box.width - panel.width - 2 * space), y: Math.round(y - space)};
}
// Where a bar goes: over the box, under it when there is no room, or else inside it.
function barPlace(box, bar, screen, gap) {
    const space = gap === undefined ? 12 : gap;
    const x = Math.max(space, Math.min(screen.width - bar.width - space, box.x + (box.width - bar.width) / 2));
    const over = box.y - bar.height - space, under = box.y + box.height + space;
    const y = over >= space ? over : under + bar.height + space <= screen.height ? under
        : Math.max(space, Math.min(screen.height - bar.height, box.y + box.height) - bar.height - space);
    return {x: Math.round(x), y: Math.round(y), above: over >= space};
}
// The box in pixels of its picture, for the script that crops it.
function pixels(box, ratio) {
    return [box.x, box.y, box.width, box.height].map(value => Math.round(value * ratio));
}
// The size to ask a grab for so that it holds `length` pixels: it takes whole units of the desktop,
// and at a scale like 1.25 only some of them are whole pixels too. What is over is cut afterwards.
function grabLength(length, scale) {
    let step = 1;
    while (step < 120 && Math.abs(step * scale - Math.round(step * scale)) > .001)
        step++;
    return Math.ceil(length / scale / step - 1e-6) * step;
}
function cursor(edge) {
    return {n: Qt.SizeVerCursor, s: Qt.SizeVerCursor, e: Qt.SizeHorCursor, w: Qt.SizeHorCursor,
        nw: Qt.SizeFDiagCursor, se: Qt.SizeFDiagCursor, ne: Qt.SizeBDiagCursor, sw: Qt.SizeBDiagCursor}[edge] ?? Qt.ArrowCursor;
}
