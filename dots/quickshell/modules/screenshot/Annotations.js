.pragma library
.import "Region.js" as Region

// What is drawn over a screenshot. An annotation is a plain object that nothing changes: an edit
// makes another one, so the history only keeps lists of them.
//   {tool, points: [{x, y}], colour, width, and for a text: text, font, size; for a badge: number}

const COLOURS = ["#ff5252", "#ff9f43", "#ffd93d", "#4cd964", "#40c9d8", "#3d8bff", "#a66bff", "#ff6bb5", "#ffffff", "#000000"];
// The tools of each button; the first one is the one it starts with.
const FAMILIES = {
    select: ["select"],
    rectangle: ["rectangle", "rectangle-filled"],
    ellipse: ["ellipse", "ellipse-filled"],
    arrow: ["arrow", "polyline", "curve", "line", "double"],
    pencil: ["pencil", "highlighter"],
    text: ["text"],
    mosaic: ["mosaic"],
    badge: ["badge"]
};
// Drawn by an item whose annotation is gone, until the item goes too.
const NOTHING = {tool: "", points: [{x: 0, y: 0}], colour: "#000000", width: 1, number: 0, text: "", font: "", size: 10};
const BOXES = ["rectangle", "rectangle-filled", "ellipse", "ellipse-filled", "mosaic", "text"];
const STROKES = ["pencil", "highlighter"];

function familyOf(tool) {
    return Object.keys(FAMILIES).find(name => FAMILIES[name].includes(tool)) || "select";
}
function create(tool, x, y, style) {
    const shape = {tool: tool, points: [{x: x, y: y}], colour: style.colour, width: style.width};
    if (tool === "text")
        Object.assign(shape, {points: [{x: x, y: y}, {x: x + 220, y: y + style.size * 1.5}], text: "", font: style.font, size: style.size});
    return shape;
}
function edit(shape, changes) {
    return Object.assign({}, shape, changes);
}
function nextNumber(shapes) {
    return 1 + shapes.reduce((highest, shape) => shape.tool === "badge" ? Math.max(highest, shape.number) : highest, 0);
}
function distance(a, b) {
    return Math.hypot(a.x - b.x, a.y - b.y);
}
function middle(a, b) {
    return {x: (a.x + b.x) / 2, y: (a.y + b.y) / 2};
}
// A point at the nearest multiple of 45 degrees around another one.
function straighten(from, to) {
    const length = distance(from, to), angle = Math.round(Math.atan2(to.y - from.y, to.x - from.x) / (Math.PI / 4)) * Math.PI / 4;
    return {x: from.x + length * Math.cos(angle), y: from.y + length * Math.sin(angle)};
}
function bow(a, b) {
    const centre = middle(a, b);
    return {x: centre.x + (b.y - a.y) * .25, y: centre.y - (b.x - a.x) * .25};
}
// The drawing as the pointer goes on; `constrained` is Shift.
function extend(shape, x, y, constrained) {
    const first = shape.points[0], to = {x: x, y: y};
    if (STROKES.includes(shape.tool)) {
        if (constrained)
            return edit(shape, {points: [first, straighten(first, to)]});
        const last = shape.points[shape.points.length - 1];
        return distance(last, to) < 1.5 ? shape : edit(shape, {points: shape.points.concat([to])});
    }
    if (shape.tool === "badge")
        return edit(shape, {points: [to]});
    if (shape.tool === "polyline") {
        const fixed = shape.points.slice(0, Math.max(1, shape.points.length - 1)), previous = fixed[fixed.length - 1];
        return edit(shape, {points: fixed.concat([constrained ? straighten(previous, to) : to])});
    }
    if (BOXES.includes(shape.tool)) {
        if (constrained) {
            const side = Math.max(Math.abs(x - first.x), Math.abs(y - first.y));
            to.x = first.x + side * (x < first.x ? -1 : 1);
            to.y = first.y + side * (y < first.y ? -1 : 1);
        }
        return edit(shape, {points: [first, to]});
    }
    const end = constrained ? straighten(first, to) : to;
    return edit(shape, {points: shape.tool === "curve" ? [first, bow(first, end), end] : [first, end]});
}
// A click that moved nothing leaves no drawing behind.
function worthKeeping(shape) {
    if (shape.tool === "badge" || STROKES.includes(shape.tool))
        return true;
    if (shape.tool === "text")
        return shape.text.trim().length > 0;
    const first = shape.points[0], last = shape.points[shape.points.length - 1];
    return shape.points.length > 1 && (shape.points.length > 2 && shape.tool === "polyline" || distance(first, last) >= 4);
}

function boxOf(points) {
    const xs = points.map(point => point.x), ys = points.map(point => point.y);
    return Region.between({x: Math.min(...xs), y: Math.min(...ys)}, {x: Math.max(...xs), y: Math.max(...ys)});
}
function badgeRadius(shape) {
    return 11 + shape.width * 1.5;
}
function headLength(shape) {
    return 8 + shape.width * 3.2;
}
function curvePoints(points) {
    const [a, control, b] = points, curve = [];
    for (let step = 0; step <= 24; step++) {
        const t = step / 24, u = 1 - t;
        curve.push({x: u * u * a.x + 2 * u * t * control.x + t * t * b.x, y: u * u * a.y + 2 * u * t * control.y + t * t * b.y});
    }
    return curve;
}
// The line that a shape draws, as points.
function outline(shape) {
    const points = shape.points;
    if (shape.tool === "curve" && points.length === 3)
        return curvePoints(points);
    if (shape.tool === "badge") {
        const centre = points[0], radius = badgeRadius(shape);
        return [{x: centre.x - radius, y: centre.y - radius}, {x: centre.x + radius, y: centre.y + radius}];
    }
    const box = boxOf(points), right = box.x + box.width, bottom = box.y + box.height;
    if (shape.tool.startsWith("ellipse")) {
        const ring = [];
        for (let step = 0; step <= 48; step++) {
            const angle = step / 48 * 2 * Math.PI;
            ring.push({x: box.x + box.width / 2 * (1 + Math.cos(angle)), y: box.y + box.height / 2 * (1 + Math.sin(angle))});
        }
        return ring;
    }
    if (BOXES.includes(shape.tool))
        return [{x: box.x, y: box.y}, {x: right, y: box.y}, {x: right, y: bottom}, {x: box.x, y: bottom}, {x: box.x, y: box.y}];
    return points;
}
// The box that a shape selects with, and the room that it paints on.
function bounds(shape) {
    return boxOf(outline(shape));
}
function paintBox(shape) {
    const box = bounds(shape), head = ["arrow", "double", "curve", "polyline"].includes(shape.tool) ? headLength(shape) : 0;
    const margin = Math.ceil(shape.width / 2 + head) + 2;
    return {x: box.x - margin, y: box.y - margin, width: box.width + 2 * margin, height: box.height + 2 * margin};
}

function near(point, a, b) {
    const length = (b.x - a.x) ** 2 + (b.y - a.y) ** 2;
    const t = length ? Math.max(0, Math.min(1, ((point.x - a.x) * (b.x - a.x) + (point.y - a.y) * (b.y - a.y)) / length)) : 0;
    return distance(point, {x: a.x + t * (b.x - a.x), y: a.y + t * (b.y - a.y)});
}
function touches(shape, x, y, reach) {
    const point = {x: x, y: y}, line = outline(shape);
    if (shape.tool === "badge")
        return distance(point, shape.points[0]) <= badgeRadius(shape) + reach;
    if (["rectangle-filled", "ellipse-filled", "mosaic", "text"].includes(shape.tool) && Region.contains(bounds(shape), x, y))
        return true;
    const width = (shape.tool === "highlighter" ? markWidth(shape) : shape.width) / 2 + reach;
    if (line.length === 1)
        return distance(point, line[0]) <= width;
    for (let index = 1; index < line.length; index++) {
        if (near(point, line[index - 1], line[index]) <= width)
            return true;
    }
    return false;
}
// The highest shape under a point, or -1.
function shapeAt(shapes, x, y, reach) {
    for (let index = shapes.length - 1; index >= 0; index--) {
        if (touches(shapes[index], x, y, reach === undefined ? 5 : reach))
            return index;
    }
    return -1;
}

function handles(shape) {
    const points = shape.points;
    if (shape.tool === "badge" || points.length < 2)
        return [];
    if (BOXES.includes(shape.tool) || STROKES.includes(shape.tool))
        return Region.handles(boxOf(points));
    if (shape.tool === "curve")
        return [Object.assign({key: 0}, points[0]), Object.assign({key: 1}, curvePoints(points)[12]), Object.assign({key: 2}, points[2])];
    return points.map((point, index) => ({key: index, x: point.x, y: point.y}));
}
function handleAt(shape, x, y, reach) {
    const handle = handles(shape).find(each => Math.abs(each.x - x) <= reach && Math.abs(each.y - y) <= reach);
    return handle ? handle.key : null;
}
// The shape with one of its handles taken to a point.
function reshape(shape, key, x, y, constrained) {
    const points = shape.points;
    if (typeof key === "string") {
        const from = boxOf(points), to = Region.resize(from, key, x, y, constrained);
        if (BOXES.includes(shape.tool))
            return edit(shape, {points: [{x: to.x, y: to.y}, {x: to.x + to.width, y: to.y + to.height}]});
        return edit(shape, {points: points.map(point => ({
            x: to.x + (from.width ? (point.x - from.x) / from.width * to.width : 0),
            y: to.y + (from.height ? (point.y - from.y) / from.height * to.height : 0)
        }))});
    }
    let to = {x: x, y: y};
    if (shape.tool === "curve" && key === 1) {
        // The handle is on the line; the point that bends it is twice as far.
        const centre = middle(points[0], points[2]);
        to = {x: 2 * x - centre.x, y: 2 * y - centre.y};
    } else if (constrained) {
        to = straighten(points[key === 0 ? 1 : key - 1], to);
    }
    return edit(shape, {points: points.map((point, index) => index === key ? to : point)});
}
function move(shape, dx, dy) {
    return edit(shape, {points: shape.points.map(point => ({x: point.x + dx, y: point.y + dy}))});
}

function markWidth(shape) {
    return 8 + shape.width * 3;
}
function command(letter, ...points) {
    return letter + points.map(point => `${point.x.toFixed(2)} ${point.y.toFixed(2)}`).join(" ");
}
function polygon(points) {
    return command("M", points[0]) + points.slice(1).map(point => command("L", point)).join("") + "Z";
}
// The head of an arrow that arrives at `tip` from `from`: its path, and where the line ends under it.
function head(shape, from, tip) {
    const length = Math.min(headLength(shape), Math.max(4, distance(from, tip))), angle = Math.atan2(tip.y - from.y, tip.x - from.x);
    const at = (along, across) => ({x: tip.x - along * Math.cos(angle) - across * Math.sin(angle), y: tip.y - along * Math.sin(angle) + across * Math.cos(angle)});
    return {path: polygon([tip, at(length, length * .52), at(length * .78, 0), at(length, -length * .52)]), end: at(length * .78, 0)};
}
function line(points) {
    return command("M", points[0]) + points.slice(1).map(point => command("L", point)).join("");
}
// A hand-drawn line without its corners: each point bends the line between two middles.
function smooth(points) {
    if (points.length === 1)
        return command("M", points[0]) + command("L", {x: points[0].x + .01, y: points[0].y});
    let path = command("M", points[0]);
    for (let index = 1; index < points.length - 1; index++)
        path += command("Q", points[index], middle(points[index], points[index + 1]));
    return path + command("L", points[points.length - 1]);
}
function roundedBox(box, radius) {
    const r = Math.min(radius, box.width / 2, box.height / 2), right = box.x + box.width, bottom = box.y + box.height;
    const at = (x, y) => ({x: x, y: y});
    return command("M", at(box.x + r, box.y)) + command("L", at(right - r, box.y)) + command("Q", at(right, box.y), at(right, box.y + r))
        + command("L", at(right, bottom - r)) + command("Q", at(right, bottom), at(right - r, bottom))
        + command("L", at(box.x + r, bottom)) + command("Q", at(box.x, bottom), at(box.x, bottom - r))
        + command("L", at(box.x, box.y + r)) + command("Q", at(box.x, box.y), at(box.x + r, box.y)) + "Z";
}
function ring(box) {
    const rx = box.width / 2, ry = box.height / 2, left = {x: box.x, y: box.y + ry}, right = {x: box.x + box.width, y: box.y + ry};
    const arc = to => `A${rx.toFixed(2)} ${ry.toFixed(2)} 0 1 1 ${to.x.toFixed(2)} ${to.y.toFixed(2)}`;
    return rx && ry ? command("M", left) + arc(right) + arc(left) + "Z" : "";
}
// The SVG paths of a shape: what is painted as a line and what is filled.
function paths(shape) {
    const points = shape.points, last = points[points.length - 1];
    switch (shape.tool) {
    case "rectangle":
    case "rectangle-filled":
        return points.length < 2 ? {line: "", fill: ""} : {[shape.tool === "rectangle" ? "line" : "fill"]: roundedBox(boxOf(points), 4)};
    case "ellipse":
    case "ellipse-filled":
        return points.length < 2 ? {line: "", fill: ""} : {[shape.tool === "ellipse" ? "line" : "fill"]: ring(boxOf(points))};
    case "pencil":
    case "highlighter":
        return {line: smooth(points)};
    case "line":
        return points.length < 2 ? {line: ""} : {line: line(points)};
    case "arrow":
    case "polyline": {
        if (points.length < 2 || distance(points[points.length - 2], last) < 1)
            return {line: points.length > 2 ? line(points.slice(0, -1)) : ""};
        const arrow = head(shape, points[points.length - 2], last);
        return {line: line(points.slice(0, -1).concat([arrow.end])), fill: arrow.path};
    }
    case "double": {
        if (points.length < 2 || distance(points[0], last) < 1)
            return {line: ""};
        // Two heads that would not fit are smaller instead of crossing.
        const fitted = distance(points[0], last) < 2.2 * headLength(shape) ? middle(points[0], last) : null;
        const start = head(shape, fitted || last, points[0]), end = head(shape, fitted || points[0], last);
        return {line: line([start.end, end.end]), fill: start.path + end.path};
    }
    case "curve": {
        if (points.length < 3 || distance(points[0], last) < 1)
            return {line: ""};
        // The head looks where the curve comes from a head's length before its end.
        const curve = curvePoints(points);
        const from = curve.slice().reverse().find(point => distance(point, last) >= headLength(shape) * .8) || points[0];
        const arrow = head(shape, from, last);
        const body = curve.filter(point => distance(point, last) > headLength(shape) * .78);
        return {line: line((body.length ? body : [points[0]]).concat([arrow.end])), fill: arrow.path};
    }
    default:
        return {};
    }
}

// The lists that Undo and Redo go through.
function history(shapes) {
    return {shapes: shapes || [], past: [], future: []};
}
function commit(state, shapes) {
    return {shapes: shapes, past: state.past.concat([state.shapes]).slice(-200), future: []};
}
function undo(state) {
    return state.past.length ? {shapes: state.past[state.past.length - 1], past: state.past.slice(0, -1), future: [state.shapes].concat(state.future)} : state;
}
function redo(state) {
    return state.future.length ? {shapes: state.future[0], past: state.past.concat([state.shapes]), future: state.future.slice(1)} : state;
}
