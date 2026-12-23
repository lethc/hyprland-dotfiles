.pragma library

function label(name, translate) {
    const t = translate || (value => value);
    const names = {"special:notes": "Notas", "special:todos": "Tareas", "K:extra": "Extra", "L:extraOne": "Extra I", "M:extraTwo": "Extra II"};
    if (Object.prototype.hasOwnProperty.call(names, name)) return t(names[name]);
    return /^[1-9][0-9]*$/.test(name) ? t("Espacio ") + name : name.replace(/^special:/, "");
}

// `homeOf` (see homes) adds the named workspaces that belong to a monitor, open or not.
function workspaces(existing, windows, translate, homeOf) {
    const byName = Object.create(null);
    function add(name, monitor) {
        if (!name || name === "special:quickshell-dock") return;
        if (!byName[name]) byName[name] = {name: name, label: label(name, translate), monitor: monitor || "", count: 0};
        else if (monitor) byName[name].monitor = monitor;
    }
    for (let i = 1; i <= 10; ++i) add(String(i), "");
    for (const name of Object.keys(homeOf || {})) if (!/^[0-9]+$/.test(name) && !name.startsWith("special:")) add(name, "");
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

function windowRect(window) {
    const at = window?.lastIpcObject?.at;
    const size = window?.lastIpcObject?.size;
    if (!at || !size || ![at[0], at[1], size[0], size[1]].every(Number.isFinite) || size[0] <= 0 || size[1] <= 0)
        return null;
    return {x: at[0], y: at[1], width: size[0], height: size[1]};
}

function shareSlot(a, b) {
    const width = Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x);
    const height = Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y);
    return width > 0 && height > 0 && width * height >= 0.94 * Math.max(a.width * a.height, b.width * b.height);
}

function previewLayout(windows, monitor, width, height) {
    const frames = windows.map(windowRect);
    if (!frames.length)
        return [];
    // A grid keeps all windows reachable before IPC supplies geometry or when
    // monocle (or coincident floaters) puts multiple windows in the same slot.
    if (frames.some(frame => !frame) || frames.some((frame, index) => frames.slice(0, index).some(other => shareSlot(frame, other)))) {
        const columns = frames.length <= 1 ? 1 : frames.length <= 4 ? 2 : 3;
        const rows = Math.ceil(frames.length / columns);
        const gap = 6;
        const cellWidth = Math.max(0, (width - (columns - 1) * gap) / columns);
        const cellHeight = Math.max(0, (height - (rows - 1) * gap) / rows);
        return frames.map((_, index) => ({
            x: index % columns * (cellWidth + gap),
            y: Math.floor(index / columns) * (cellHeight + gap),
            width: cellWidth,
            height: cellHeight
        }));
    }

    // Include off-screen windows in scrolling layouts while preserving the
    // monitor origin for windows that occupy only part of the desktop.
    const bounds = monitor?.width > 0 && monitor?.height > 0 ? [monitor, ...frames] : frames;
    const left = Math.min(...bounds.map(frame => frame.x));
    const top = Math.min(...bounds.map(frame => frame.y));
    const right = Math.max(...bounds.map(frame => frame.x + frame.width));
    const bottom = Math.max(...bounds.map(frame => frame.y + frame.height));
    const scaleX = width / (right - left);
    const scaleY = height / (bottom - top);
    return frames.map(frame => {
        const tileWidth = frame.width * scaleX;
        const tileHeight = frame.height * scaleY;
        const inset = Math.min(2, tileWidth / 4, tileHeight / 4);
        return {
            x: (frame.x - left) * scaleX + inset,
            y: (frame.y - top) * scaleY + inset,
            width: tileWidth - 2 * inset,
            height: tileHeight - 2 * inset
        };
    });
}

// The monitor a rule of Hyprland gives to each workspace: {"1": "HDMI-A-1"}. An empty one opens there.
function homes(rules) {
    const result = Object.create(null);
    for (const rule of Array.isArray(rules) ? rules : [])
        if (rule && rule.enabled !== false && typeof rule.workspaceString === "string" && rule.monitor)
            result[rule.workspaceString.replace(/^name:/, "")] = rule.monitor;
    return result;
}

// Each workspace under the monitor it is on, in the order given (left to right); a named one that is
// not open, under the monitor its rule gives it. The numbers not in use go last, in a compact group.
// With one monitor they are all together.
function groups(records, monitorNames, translate, homeOf) {
    const t = translate || (value => value);
    const monitors = monitorNames.filter((name, index, names) => name && names.indexOf(name) === index);
    if (monitors.length < 2) {
        return records.length ? [{name: monitors[0] || "eDP-1", label: (monitors[0] || "eDP-1") + " · " + t("Todos los espacios"), empty: false, workspaces: records}] : [];
    }
    const home = record => monitors.includes(homeOf?.[record.name]) ? homeOf[record.name] : "";
    const place = record => {
        if (monitors.includes(record.monitor)) return record.monitor;
        if (record.count > 0) return home(record) || monitors[0];
        return /^[0-9]+$/.test(record.name) ? "" : home(record);
    };
    const unused = records.filter(record => !place(record));
    const opensOn = unused.length && unused.every(record => home(record) === home(unused[0])) ? home(unused[0]) : "";
    return monitors.map(name => ({name: name, label: name, empty: false, workspaces: records.filter(record => place(record) === name)}))
        .concat([{name: "", label: opensOn ? t("Vacíos · se abren en ") + opensOn : t("Vacíos · se abren en el monitor en uso"), empty: true, workspaces: unused}])
        .filter(group => group.workspaces.length);
}
