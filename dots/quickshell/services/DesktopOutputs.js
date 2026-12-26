.pragma library
// On which monitors each desktop widget is shown. A choice is a monitor's name,
// ALL, or "" for a widget that follows the general choice.

var ALL = "*";

// The general monitor: the chosen one while it is connected, else the first.
function general(monitor, names) {
    return names.indexOf(monitor) >= 0 ? monitor : names[0] || "";
}
// A widget's main monitor, whose places are the ones other monitors start from.
function main(choice, monitor, names) {
    return choice && names.indexOf(choice) >= 0 ? choice : general(monitor, names);
}
function shown(choice, monitor, all, names) {
    // A widget sent to a monitor that is not connected follows the rest meanwhile.
    const own = choice === ALL || names.indexOf(choice) >= 0;
    if (own ? choice === ALL : all)
        return names.slice();
    const name = main(choice, monitor, names);
    return name ? [name] : [];
}

// --------------------------------------------------- places on each monitor
// `layouts` is {monitor: {positions, order, widgetOrder} and the
// place of each widget by its key}, only with what was
// moved on that monitor. The rest comes from the shared places.
function own(layouts, output, field) {
    const entry = layouts && layouts[output];
    return entry && entry[field] !== undefined ? entry[field] : undefined;
}
function withOwn(layouts, output, patch) {
    const next = Object.assign({}, layouts);
    next[output] = Object.assign({}, next[output], patch);
    return next;
}
// Applies `edit(layout)` to every monitor; what it returns replaces the layout.
function mapLayouts(layouts, edit) {
    const next = {};
    for (const output in layouts) {
        const entry = edit(Object.assign({}, layouts[output]));
        if (Object.keys(entry).length) next[output] = entry;
    }
    return next;
}
