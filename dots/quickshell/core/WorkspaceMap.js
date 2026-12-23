.pragma library

// The small plan of a workspace: its windows where they are on the screen, in whole pixels of
// a box a few pixels wide.

// What the windows have of a monitor: its size in layout units less the bar and the dock.
function area(monitor) {
    if (!monitor || !(monitor.width > 0) || !(monitor.height > 0))
        return null;
    const scale = monitor.scale > 0 ? monitor.scale : 1;
    const turned = monitor.transform % 2 === 1;
    const reserved = monitor.reserved || [0, 0, 0, 0];
    return {
        x: monitor.x + reserved[0],
        y: monitor.y + reserved[1],
        width: (turned ? monitor.height : monitor.width) / scale - reserved[0] - reserved[2],
        height: (turned ? monitor.width : monitor.height) / scale - reserved[1] - reserved[3]
    };
}

function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
}

// A pixel of air between neighbours, none against the edge of the box.
function span(from, to, room) {
    const start = clamp(Math.round(from * room), 0, room - 2);
    const end = clamp(Math.round(to * room), start + 2, room);
    return [start, end < room && end - start > 2 ? end - start - 1 : end - start];
}

// Near enough to count as covered: a cascade steps less than two pixels at this size.
var slack = 2;
function covers(front, back) {
    return front.x <= back.x + slack && front.y <= back.y + slack
        && front.x + front.width >= back.x + back.width - slack
        && front.y + front.height >= back.y + back.height - slack;
}
function meets(a, b) {
    return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}

// Lists from Hyprland are not JavaScript arrays (Array.isArray says no): look at their length.
// `windows`: {address, at, size, floating, fullscreen, hidden, order, active}, `order` being how
// long ago each had the focus. The windows another one covers show as lines over it, two at
// most, like a stack of cards. `over` marks a piece drawn on top of another one.
function pieces(windows, box, width, height) {
    if (!box || !(box.width > 0) || !(box.height > 0))
        return [];
    const rank = w => [w.fullscreen ? 0 : 1, w.floating ? 0 : 1, w.order >= 0 ? w.order : 1e9];
    const drawn = windows.filter(w => !w.hidden && w.address && w.at?.length === 2 && w.size?.length === 2 && w.size[0] > 0 && w.size[1] > 0).map(w => {
        const left = (w.at[0] - box.x) / box.width, top = (w.at[1] - box.y) / box.height;
        const across = span(left, left + w.size[0] / box.width, width), down = span(top, top + w.size[1] / box.height, height);
        return {address: w.address, active: !!w.active, x: across[0], y: down[0], width: across[1], height: down[1], rank: rank(w), behind: []};
    }).sort((a, b) => a.rank[0] - b.rank[0] || a.rank[1] - b.rank[1] || a.rank[2] - b.rank[2]);
    const fronts = [];
    for (const piece of drawn) {
        const front = fronts.find(other => covers(other, piece));
        if (front)
            front.behind.push(piece);
        else
            fronts.push(piece);
    }
    const shown = [];
    fronts.forEach((front, index) => {
        const lines = Math.max(0, Math.min(2, front.behind.length, Math.floor((front.height - 4) / 2)));
        const z = fronts.length - index;
        const over = fronts.slice(index + 1).some(other => meets(front, other));
        for (let line = 1; line <= lines; ++line) {
            const piece = front.behind[line - 1], inset = Math.min(line * 2, Math.floor((front.width - 2) / 2));
            shown.push({address: piece.address, active: piece.active, x: front.x + inset, y: front.y + 2 * (lines - line), width: front.width - 2 * inset, height: 1, z: z, over: false});
        }
        shown.push({address: front.address, active: front.active, x: front.x, y: front.y + 2 * lines, width: front.width, height: front.height - 2 * lines, z: z, over: over});
    });
    // By address: a piece keeps its place in the list, and moves instead of jumping.
    return shown.sort((a, b) => a.address < b.address ? -1 : a.address > b.address ? 1 : 0);
}

// The radius of each corner of a piece, clockwise from the top left. Near a corner of the box it
// follows the capsule around the plan (`outer`); between windows it keeps the small one.
function corners(piece, width, height, outer, inner) {
    if (!piece)
        return [0, 0, 0, 0];
    const left = piece.x, top = piece.y, right = width - piece.x - piece.width, bottom = height - piece.y - piece.height;
    const most = Math.min(piece.width, piece.height) / 2;
    return [[left, top], [right, top], [right, bottom], [left, bottom]].map(gap => Math.min(most, Math.max(inner, outer - Math.max(gap[0], gap[1]))));
}

// The piece under a point, the front one first, or null.
function pieceAt(list, x, y) {
    const hit = list.filter(p => x >= p.x - 1 && x < p.x + p.width + 1 && y >= p.y - 1 && y < p.y + p.height + 1);
    return hit.sort((a, b) => b.z - a.z || b.height - a.height)[0] || null;
}
