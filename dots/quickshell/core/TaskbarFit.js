.pragma library

// How the bar's application list uses the room it has. Three steps, widest first:
//   names   every icon with its name, as long as all of them fit
//   active  icons, with the name kept only in the active application
//   icons   icons alone, the active one highlighted
// The applications are the segments of one capsule.
var gap = 2;
var iconWidth = 26;
// What a segment takes besides its name: icon, the space after it and both ends.
var nameExtra = 35;
// Below this a shortened name says nothing; the icon alone is clearer.
var shortestActive = 90;

// Between the capsule's edge and its segments. A lone application fills the capsule.
function inset(count) {
    return count > 1 ? 2 : 0;
}
function total(widths) {
    return widths.reduce((sum, width) => sum + width, 0) + Math.max(0, widths.length - 1) * gap + 2 * inset(widths.length);
}

// `names` holds the width of each application with its name; `active` is an index or -1.
function fit(names, active, room) {
    if (total(names) <= room)
        return {mode: "names", widths: names.slice(), width: total(names)};
    const widths = names.map(() => iconWidth);
    if (active >= 0 && active < names.length) {
        const spare = room - (total(widths) - iconWidth);
        const wanted = names[active];
        if (spare >= Math.min(wanted, shortestActive)) {
            widths[active] = Math.floor(Math.min(wanted, spare));
            return {mode: "active", widths: widths, width: total(widths)};
        }
    }
    return {mode: "icons", widths: widths, width: total(widths)};
}
