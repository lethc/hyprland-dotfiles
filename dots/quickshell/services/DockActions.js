.pragma library

// What an application offers besides opening it: the actions of its .desktop file and the files
// it opened last (scripts/recent-files.py). For the dock's right-click menu.
function plain(value) { return String(value || "").toLowerCase().replace(/[^a-z0-9]/g, ""); }
function isNewWindow(id) { return ["newwindow", "newemptywindow"].includes(plain(id)); }
function isPrivate(id) { return /private|incognito/.test(plain(id)); }

// The program a command really runs: past "env", its variables, a wrapper script and "-bin".
function program(command) {
    for (const part of Array.from(command || [])) {
        const name = part.split("/").pop();
        if (name === "env" || /^\w+=/.test(part) || /\.sh$/.test(name)) continue;
        return /^-|^(sh|bash|python3?|flatpak|snap|gtk-launch)$/.test(name) ? "" : name.replace(/-bin$/, "");
    }
    return "";
}
// Opera's package gives its private window the command of a normal one, so it needs its own
// flag. From any other application, a "private" action that is the plain command is a lie.
function command(app, action) {
    const own = Array.from(action.command || []);
    if (!isPrivate(action.id) || own.join("\n") !== Array.from(app.command || []).join("\n")) return own;
    return /^opera/.test(program(own)) ? own.concat(["--private"]) : [];
}
function find(app, id) {
    return Array.from(app?.actions || []).find(action => action.id === id) || null;
}
function newWindow(app) {
    return Array.from(app?.actions || []).find(action => isNewWindow(action.id) && command(app, action).length) || null;
}
// Its other actions, in its order. A new window has the menu's own row.
function actions(app) {
    return Array.from(app?.actions || []).filter(action => action.name && !isNewWindow(action.id) && command(app, action).length);
}
function icon(id) {
    const key = plain(id);
    if (isPrivate(key)) return "domino_mask";
    if (/quit|exit/.test(key)) return "logout";
    if (/profile|account/.test(key)) return "manage_accounts";
    if (/setting|preference/.test(key)) return "settings";
    if (/^new(?!s)/.test(key)) return "note_add";
    return "arrow_right";
}

// files: [{path, name, apps: [{name, exec}]}], the last one used first.
function recentFiles(app, files, limit) {
    if (!app) return [];
    const keys = [app.id, app.startupClass, program(app.command)].map(plain).filter(Boolean);
    const opened = by => keys.includes(plain(by.name)) || keys.includes(plain(program(String(by.exec || "").replace(/['"]/g, "").split(/\s+/))));
    return (files || []).filter(file => file.apps.some(opened)).slice(0, limit);
}
