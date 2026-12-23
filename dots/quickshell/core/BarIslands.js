.pragma library

// How the bar's controls gather in islands of glass ("islands" and "mix"): the workspaces, the
// system and the controls. The clock, the applications and the menu stay on the bar itself.

// Glass around the controls of an island, and air between two of them.
var pad = 6;
var apart = 8;
var system = ["ram", "disk", "cpu", "network-speed"];

function kindOf(key) {
    if (["clock", "left:applications", "left:menu"].includes(key))
        return "";
    if (key.startsWith("left:"))
        return "spaces";
    return system.includes(key) ? "system" : "controls";
}

// The system goes first in each stretch of the bar, so that it makes one island wherever the
// user put its parts; the rest keeps its order.
function gather(keys) {
    const result = [];
    let stretch = [];
    const close = () => {
        result.push(...stretch.filter(key => kindOf(key) === "system"), ...stretch.filter(key => kindOf(key) !== "system"));
        stretch = [];
    };
    for (const key of keys) {
        if (kindOf(key)) {
            stretch.push(key);
        } else {
            close();
            result.push(key);
        }
    }
    close();
    return result;
}

// [{kind, first, last}]: neighbours of the same kind share an island.
function islands(keys) {
    const found = [];
    let previous = "";
    for (const key of keys) {
        const kind = kindOf(key);
        if (kind && kind === previous)
            found[found.length - 1].last = key;
        else if (kind)
            found.push({kind: kind, first: key, last: key});
        previous = kind;
    }
    return found;
}

// Room before and after a control, besides the spacing between any two. `columns`: the system
// is drawn as columns side by side, two pixels apart.
function lead(keys, key, spacing, columns) {
    const index = keys.indexOf(key);
    if (index < 0 || !kindOf(key))
        return 0;
    const previous = keys[index - 1];
    if (previous === undefined)
        return pad;
    if (kindOf(previous) !== kindOf(key))
        return pad + apart - spacing;
    return columns && isColumn(previous) && isColumn(key) ? 2 - spacing : 0;
}
function trail(keys, key) {
    const index = keys.indexOf(key);
    if (index < 0 || !kindOf(key))
        return 0;
    const next = keys[index + 1];
    return next === undefined || kindOf(next) !== kindOf(key) ? pad : 0;
}
function isColumn(key) {
    return key !== "network-speed" && system.includes(key);
}
