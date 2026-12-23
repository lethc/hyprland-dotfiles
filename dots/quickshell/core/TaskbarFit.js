.pragma library

// How the bar's application list uses the room it has. Three steps, widest first:
//   names   every name, as long as all of them fit
//   active  icons, with the name kept beside the icon of the active application
//   icons   icons alone, the active one highlighted
var gap = 4;
var iconWidth = 26;
// Icon and the space beside it, on top of what a name takes by itself.
var iconExtra = 14;
// Below this a shortened name says nothing; the icon alone is clearer.
var shortestActive = 90;

function total(widths) {
    return widths.reduce((sum, width) => sum + width, 0) + Math.max(0, widths.length - 1) * gap;
}

// `names` holds the width of each application as a name; `active` is an index or -1.
function fit(names, active, room) {
    if (total(names) <= room)
        return {mode: "names", widths: names.slice(), width: total(names)};
    const widths = names.map(() => iconWidth);
    if (active >= 0 && active < names.length) {
        const spare = room - (total(widths) - iconWidth);
        const wanted = names[active] + iconExtra;
        if (spare >= Math.min(wanted, shortestActive)) {
            widths[active] = Math.floor(Math.min(wanted, spare));
            return {mode: "active", widths: widths, width: total(widths)};
        }
    }
    return {mode: "icons", widths: widths, width: total(widths)};
}
