.pragma library

// The room a widget takes from the left and the right edge of a desktop `width` wide: up to its far
// side, from the edge it is nearer to. In the middle it would leave no useful room on either side:
// it takes none.
const MOST = 0.4;

function column(rect, width) {
    if (!rect || !(width > 0) || !(rect.w > 0))
        return [0, 0];
    const left = Math.ceil(rect.x + rect.w), right = Math.ceil(width - rect.x);
    const least = Math.min(left, right);
    if (least <= 0 || least > width * MOST)
        return [0, 0];
    return left < right ? [left, 0] : [0, right];
}
// The same for several widgets: each side keeps the widest one. Both sides together leave at least
// half of the monitor, or only the wider one counts.
function columns(rects, width) {
    const sides = (rects || []).map(rect => column(rect, width));
    const left = Math.max(0, ...sides.map(side => side[0])), right = Math.max(0, ...sides.map(side => side[1]));
    if (left + right <= width / 2 || !left || !right)
        return [left, right];
    return left > right ? [left, 0] : [0, right];
}
function lua(spaces) {
    return "{" + Object.keys(spaces).sort().map(name => "[" + JSON.stringify(name) + "]={"
        + Number(spaces[name][0]) + "," + Number(spaces[name][1]) + "}").join(",") + "}";
}
// "mode name" lines from config/window_actions.lua.
function modes(text) {
    const result = {};
    for (const line of text.split("\n")) {
        const at = line.indexOf(" ");
        if (at > 0)
            result[line.slice(at + 1)] = line.slice(0, at);
    }
    return result;
}
