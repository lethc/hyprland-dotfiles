.pragma library

function label(name, translate) {
    const t = translate || (value => value);
    const names = {"special:notes": "Notas", "special:todos": "Tareas", "K:extra": "Extra", "L:extraOne": "Extra I", "M:extraTwo": "Extra II"};
    if (Object.prototype.hasOwnProperty.call(names, name)) return t(names[name]);
    return /^[1-9][0-9]*$/.test(name) ? t("Espacio ") + name : name.replace(/^special:/, "");
}

function workspaces(existing, windows, translate) {
    const byName = Object.create(null);
    function add(name, monitor) {
        if (!name || name === "special:quickshell-dock") return;
        if (!byName[name]) byName[name] = {name: name, label: label(name, translate), monitor: monitor || "", count: 0};
        else if (monitor) byName[name].monitor = monitor;
    }
    for (let i = 1; i <= 10; ++i) add(String(i), "");
    for (const workspace of existing) add(workspace.name, workspace.monitor);
    for (const window of windows) {
        const name = window.workspace;
        if (!name || name === "special:quickshell-dock") continue;
        add(name, "");
        ++byName[name].count;
    }
    return Object.keys(byName).map(name => byName[name]).sort((a, b) => {
        const an = /^[1-9][0-9]*$/.test(a.name), bn = /^[1-9][0-9]*$/.test(b.name);
        if (an && bn) return Number(a.name) - Number(b.name);
        if (an !== bn) return an ? -1 : 1;
        const as = a.name.startsWith("special:"), bs = b.name.startsWith("special:");
        if (as !== bs) return as ? 1 : -1;
        return a.name.localeCompare(b.name);
    });
}

function matches(query, fields) {
    const words = query.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean);
    const text = fields.join(" ").toLocaleLowerCase();
    return words.every(word => text.includes(word));
}

// Stable desktop categories; a hotplug merges them onto the remaining screen.
function groups(records, monitorNames, translate) {
    const t = translate || (value => value);
    const monitors = monitorNames.filter((name, index, names) => name && names.indexOf(name) === index);
    if (monitors.length < 2) {
        return records.length ? [{name: monitors[0] || "eDP-1", label: (monitors[0] || "eDP-1") + " · " + t("Todos los espacios"), workspaces: records}] : [];
    }
    const laptop = monitors.includes("eDP-1") ? "eDP-1" : monitors[monitors.length - 1];
    const external = monitors.includes("HDMI-A-1") ? "HDMI-A-1" : monitors.find(name => name !== laptop);
    const numbered = record => /^(?:[1-9]|10)$/.test(record.name);
    return [
        {name: external, label: external + " · " + t("Espacios 1–10"), workspaces: records.filter(numbered)},
        {name: laptop, label: laptop + " · Extras", workspaces: records.filter(record => !numbered(record))}
    ].filter(group => group.workspaces.length);
}
