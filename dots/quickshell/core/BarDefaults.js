.pragma library

// Default arrangement selected from the user's reference bar.
var left = ["left:arch", "left:workspaces", "left:applications", "left:menu"];
// Theme and power retain their optional native slots, hidden by ControlLayout defaults.
var status = ["sunset", "vpn", "ram", "disk", "cpu", "network-speed", "updates", "volume", "battery", "bluetooth", "network", "settings", "presentation", "clock", "theme", "power"];
var systemMetrics = ["cpu", "ram", "disk"];
var tray = ["tray:chrome_status_icon_1%3AChatGPT", "tray:chrome_status_icon_1%3A", "tray:clipse-gui%3Aclipse-gui", "tray:TelegramDesktop%3ATelegramDesktop", "tray:Fcitx%3AInput%20Method", "tray:MEGAsync%3AMEGAsync"];

// The arrow that folds the tray sits after its last icon, and stays there while it is folded.
var trayToggle = "tray-toggle";
function foldTray(keys, shown) {
    const last = keys.reduce((found, key, index) => key.startsWith("tray:") ? index : found, -1);
    if (last < 0)
        return keys;
    return keys.slice(0, last + 1).concat(trayToggle, keys.slice(last + 1)).filter(key => shown || !key.startsWith("tray:"));
}

function right(trayKeys) {
    return tray.filter(key => trayKeys.includes(key))
        .concat(trayKeys.filter(key => !tray.includes(key)))
        .concat(status);
}

// Tray icons never shown: Blueberry's duplicates the Bluetooth tile of the bar. Compared with the
// item's id (the application's own name), ignoring case.
var hiddenTray = ["blueberry"];
function trayHidden(item) {
    return hiddenTray.includes(String(item?.id || "").toLowerCase());
}

// Electron applications often share the generic chrome_status_icon_1 id, so the title tells
// them apart, and a repeated identity gets a "#n" suffix. No item: an icon that is closing.
function trayIdentity(item) {
    return String(item?.id || "tray") + ":" + String(item?.title || item?.tooltipTitle || "");
}
function trayKey(items, index) {
    const id = trayIdentity(items[index]);
    let previous = 0;
    for (let i = 0; i < index; ++i)
        if (trayIdentity(items[i]) === id)
            ++previous;
    return "tray:" + encodeURIComponent(id) + (previous ? "#" + previous : "");
}
