.pragma library

// Pure helpers for HyprSettings: validation and the Lua sent to `hyprctl eval`.
// The same schema (config/hypr-options.json) is enforced again by
// config/user_settings.lua when Hyprland starts.

function option(schema, key) {
    return (schema && Array.isArray(schema.options) ? schema.options : []).find(o => o.key === key) || null;
}

// Returns the accepted value, or undefined when it does not fit the option.
function validate(opt, value) {
    if (!opt)
        return undefined;
    switch (opt.type) {
    case "bool":
        return typeof value === "boolean" ? value : undefined;
    case "int":
    case "float": {
        if (typeof value !== "number" || !Number.isFinite(value))
            return undefined;
        if (opt.type === "int" && !Number.isInteger(value))
            return undefined;
        if (value < opt.min || value > opt.max)
            return undefined;
        return opt.type === "float" ? Math.round(value * 10000) / 10000 : value;
    }
    case "choice":
        return (opt.options || []).some(choice => choice.value === value) ? value : undefined;
    }
    return undefined;
}

function luaValue(value) {
    if (typeof value === "boolean")
        return value ? "true" : "false";
    if (typeof value === "number")
        return String(value);
    if (typeof value === "string" && /^[A-Za-z0-9_.,:@ -]*$/.test(value))
        return JSON.stringify(value);
    return null;
}

function luaKey(part) {
    return /^[A-Za-z_][A-Za-z0-9_]*$/.test(part) ? part : "[" + JSON.stringify(part) + "]";
}

// hl.config({decoration = {blur = {enabled = false}}})
function configLua(key, value) {
    const literal = luaValue(value);
    if (literal === null || !/^[a-z_]+(\.[a-z_-]+)+$/.test(key))
        return "";
    const parts = key.split(".");
    let body = literal;
    for (let i = parts.length - 1; i >= 0; --i)
        body = "{" + luaKey(parts[i]) + " = " + body + "}";
    return "hl.config(" + body + ")";
}

function validMode(mode) {
    return ["preferred", "highres", "highrr"].includes(mode) || /^\d+x\d+(@\d+(\.\d+)?)?$/.test(mode);
}

// monitor: the hypr_settings.py entry; patch: {mode, scale, transform}.
function monitorSpec(monitor, patch) {
    const spec = {
        output: monitor.name,
        mode: monitor.width + "x" + monitor.height + "@" + monitor.refreshRate,
        position: monitor.x + "x" + monitor.y,
        scale: monitor.scale,
        transform: monitor.transform
    };
    if (patch.mode !== undefined && validMode(patch.mode))
        spec.mode = patch.mode;
    if (typeof patch.scale === "number" && patch.scale >= 0.5 && patch.scale <= 3)
        spec.scale = patch.scale;
    if (Number.isInteger(patch.transform) && patch.transform >= 0 && patch.transform <= 7)
        spec.transform = patch.transform;
    return spec;
}

function monitorLua(spec) {
    if (!/^[A-Za-z0-9_.-]+$/.test(spec.output) || !validMode(spec.mode) || !/^-?\d+x-?\d+$/.test(spec.position))
        return "";
    return "hl.monitor({output = " + JSON.stringify(spec.output) + ", mode = " + JSON.stringify(spec.mode)
        + ", position = " + JSON.stringify(spec.position) + ", scale = " + spec.scale
        + ", transform = " + spec.transform + "})";
}

// The value shown in a row: a saved choice, else what Hyprland reports, else the default.
function current(opt, overrides, live, fallback) {
    if (!opt)
        return undefined;
    const saved = validate(opt, overrides ? overrides[opt.key] : undefined);
    if (saved !== undefined)
        return saved;
    if (live && live[opt.key] !== undefined)
        return live[opt.key];
    return fallback !== undefined ? fallback : opt.default;
}

// "1920x1080@60.00" -> "1920 × 1080 · 60 Hz"
function modeLabel(mode) {
    const match = /^(\d+)x(\d+)@?([\d.]*)$/.exec(mode || "");
    if (!match)
        return mode;
    const rate = match[3] ? " · " + Math.round(Number(match[3])) + " Hz" : "";
    return match[1] + " × " + match[2] + rate;
}
