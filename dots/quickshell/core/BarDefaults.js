.pragma library

// Default arrangement selected from the user's reference bar.
var left = ["left:arch", "left:workspaces", "left:workspace-name", "left:todos", "left:notes", "left:layout", "left:separator", "left:applications", "left:menu"];
var status = ["sunset", "vpn", "battery", "ram", "disk", "cpu", "updates", "theme", "power", "volume", "notifications", "network", "settings", "clock"];
var tray = ["tray:chrome_status_icon_1%3AChatGPT", "tray:chrome_status_icon_1%3A", "tray:clipse-gui%3Aclipse-gui", "tray:TelegramDesktop%3ATelegramDesktop", "tray:Fcitx%3AInput%20Method", "tray:MEGAsync%3AMEGAsync"];

function right(trayKeys) {
    return tray.filter(key => trayKeys.includes(key))
        .concat(trayKeys.filter(key => !tray.includes(key)))
        .concat(status);
}
