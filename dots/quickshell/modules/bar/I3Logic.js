.pragma library
// Pure helpers for the i3 desktop style: workspace order, labels and tab titles.

// Normal workspaces on one output: numbered first in order, then named ones.
function workspaces(list, output) {
    const shown = (list || []).filter(w => w && w.name && !String(w.name).startsWith("special:")
        && (w.monitor?.name ?? w.lastIpcObject?.monitor) === output);
    return shown.sort((a, b) => {
        const na = /^[0-9]+$/.test(a.name) ? Number(a.name) : Infinity;
        const nb = /^[0-9]+$/.test(b.name) ? Number(b.name) : Infinity;
        return na !== nb ? na - nb : String(a.name).localeCompare(String(b.name));
    });
}

// "L:extraOne" -> "extraOne", like i3's strip of the "N:" ordering prefix.
function label(name) {
    const text = String(name || "");
    const match = /^[A-Za-z0-9]+:(.+)$/.exec(text);
    return match ? match[1] : text;
}

function windowCount(workspace) {
    const live = workspace?.toplevels?.values?.length;
    return typeof live === "number" ? live : Number(workspace?.lastIpcObject?.windows || 0);
}

// The title of the window last focused in a workspace, kept live through
// the toplevel's own title when Hyprland's snapshot names it.
function title(workspace) {
    const toplevels = workspace?.toplevels?.values || [];
    const last = String(workspace?.lastIpcObject?.lastwindow || "").replace(/^0x/, "");
    const match = toplevels.find(t => String(t.address || "").replace(/^0x/, "") === last);
    const activated = toplevels.find(t => t.activated);
    return (activated || match)?.title || workspace?.lastIpcObject?.lastwindowtitle
        || toplevels[0]?.title || label(workspace?.name);
}

// One tab per occupied workspace; the one on screen is always included.
function tabs(list, output) {
    return workspaces(list, output).filter(w => windowCount(w) > 0);
}

// i3's colour classes for a workspace button or tab.
function colorClass(workspace, monitorFocused) {
    if (workspace?.urgent)
        return "urgent";
    if (workspace?.active)
        return monitorFocused ? "focused" : "active";
    return "inactive";
}

// A stable key per status block. The poller sends a fresh array every second, so keys (not
// the blocks) decide which slots exist and a drag keeps its target. A module type used
// twice gets "#1", "#2"... as tray icons do.
function blockKeys(blocks) {
    const seen = {};
    return (blocks || []).map(block => {
        const name = String(block?.name || "");
        const count = seen[name] || 0;
        seen[name] = count + 1;
        return "i3:" + name + (count ? "#" + count : "");
    });
}

function blockFor(blocks, key) {
    const index = blockKeys(blocks).indexOf(key);
    return index < 0 ? null : blocks[index];
}

function isBlock(key) {
    return String(key || "").startsWith("i3:");
}

// Pixels before an item, by what sits before it. Status blocks keep i3bar's 13 px (4 px,
// the separator, 8 px); the tray icons keep their 6 px spacing and are set 12 px off the
// status line, 8 px when the tray comes first.
function gap(previous, key) {
    if (!previous)
        return 0;
    if (isBlock(key))
        return isBlock(previous) ? 13 : 8;
    return isBlock(previous) ? 12 : 6;
}
