.pragma library

var longest = 28, most = 4;

// The pills on screen after an event of scripts/input-watch.py: letters join in one of text, and
// what is repeated counts. [{id, text}, {id, key, mods, count} or {id, click, mods, count}]
function add(pills, event) {
    if (!event || event.hide)
        return [];
    const last = pills[pills.length - 1], id = (last?.id ?? 0) + 1, earlier = pills.slice(0, -1), mods = event.mods || [];
    if (typeof event.text === "string") {
        if (last?.text === undefined)
            return event.text.trim() ? keep(pills.concat({id, text: event.text})) : keep(press(pills, id, {key: "space", mods: []}));
        return earlier.concat({id: last.id, text: Array.from(last.text + event.text).slice(-longest).join("")});
    }
    // Correcting what was just written takes it back.
    if (event.key === "BackSpace" && !mods.length && last?.text !== undefined) {
        const text = Array.from(last.text).slice(0, -1).join("");
        return text ? earlier.concat({id: last.id, text}) : earlier;
    }
    // The shortcut that ends the recording is not part of it.
    if (event.key === "r" && mods.join() === "super,shift")
        return pills;
    return keep(press(pills, id, event.click ? {click: event.click, mods} : {key: event.key || "", mods}));
}
function press(pills, id, pill) {
    const last = pills[pills.length - 1];
    if (last && last.text === undefined && last.key === pill.key && last.click === pill.click && last.mods.join() === pill.mods.join())
        return pills.slice(0, -1).concat(Object.assign({}, last, {count: last.count + 1}));
    return pills.concat(Object.assign({id, count: 1}, pill));
}
function keep(pills) {
    return pills.slice(-most);
}

var names = {
    Return: ["Enter", "Enter"], KP_Enter: ["Enter", "Enter"], Escape: ["Esc", "Esc"], BackSpace: ["⌫", "⌫"], Tab: ["Tab", "Tab"], ISO_Left_Tab: ["Tab", "Tab"],
    space: ["Espacio", "Space"], Delete: ["Supr", "Del"], Insert: ["Insert", "Insert"], Home: ["Inicio", "Home"], End: ["Fin", "End"],
    Prior: ["Re Pág", "Page Up"], Next: ["Av Pág", "Page Down"], Up: ["↑", "↑"], Down: ["↓", "↓"], Left: ["←", "←"], Right: ["→", "→"],
    Print: ["Impr Pant", "Print Screen"], Caps_Lock: ["Bloq Mayús", "Caps Lock"], Num_Lock: ["Bloq Num", "Num Lock"], Menu: ["Menú", "Menu"], Pause: ["Pausa", "Pause"],
    XF86AudioRaiseVolume: ["Subir volumen", "Volume up"], XF86AudioLowerVolume: ["Bajar volumen", "Volume down"], XF86AudioMute: ["Silenciar", "Mute"],
    XF86MonBrightnessUp: ["Subir brillo", "Brightness up"], XF86MonBrightnessDown: ["Bajar brillo", "Brightness down"],
    super: ["Super", "Super"], ctrl: ["Ctrl", "Ctrl"], alt: ["Alt", "Alt"], shift: ["Shift", "Shift"],
    left: ["Clic izquierdo", "Left click"], right: ["Clic derecho", "Right click"], middle: ["Clic central", "Middle click"]
};
function name(key, english) {
    const known = Object.prototype.hasOwnProperty.call(names, key) ? names[key][english ? 1 : 0] : "";
    return known || (Array.from(key).length === 1 ? key.toUpperCase() : key.replace(/^(XF86|KP_|dead_)/, ""));
}
// The caps of a pill: ["Ctrl", "C"], or its text.
function caps(pill, english) {
    if (pill.text !== undefined)
        return [pill.text];
    return pill.mods.map(mod => name(mod, english)).concat(pill.click ? name(pill.click, english) : pill.key ? name(pill.key, english) : []);
}

// The recorded part of a screen, {x, y, width, height} inside it, or null if it is not recorded.
// `region` is "WxH+X+Y" in the coordinates of the whole desktop, or "" for all of `output`.
function area(screen, output, region) {
    const parts = /^(\d+)x(\d+)\+(-?\d+)\+(-?\d+)$/.exec(region || "");
    if (!parts)
        return screen.name === output ? {x: 0, y: 0, width: screen.width, height: screen.height} : null;
    const [width, height, x, y] = parts.slice(1).map(Number);
    const left = Math.max(0, x - screen.x), top = Math.max(0, y - screen.y);
    const right = Math.min(screen.width, x + width - screen.x), bottom = Math.min(screen.height, y + height - screen.y);
    return right > left && bottom > top ? {x: left, y: top, width: right - left, height: bottom - top} : null;
}
function inside(area, x, y) {
    return !!area && x >= area.x && y >= area.y && x < area.x + area.width && y < area.y + area.height;
}
