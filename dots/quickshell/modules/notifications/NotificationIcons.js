.pragma library

// libnotify can put the app icon in image-path while leaving app_icon empty.
// Keep actual picture attachments separate from those icon hints.
function hintedIcon(n) {
    const hints = n.hints || {};
    const hint = hints["image-path"] || hints.image_path || "";
    if (typeof hint !== "string") return "";
    return /^[\w.-]+$/.test(hint) || /\/icons\//.test(hint) || /\.ico$/i.test(hint) ? hint : "";
}
function iconName(n) {
    return typeof n.appIcon === "string" && n.appIcon ? n.appIcon : hintedIcon(n);
}
function imageIsIcon(n) {
    const hints = n.hints || {};
    return !!hintedIcon(n) && !hints["image-data"] && !hints.image_data && !hints.icon_data;
}
function resolvedSource(icon, lookup) {
    if (!icon) return "";
    return icon.startsWith("/") || /^[a-z][a-z0-9+.-]*:/i.test(icon) ? icon : lookup(icon, "");
}
