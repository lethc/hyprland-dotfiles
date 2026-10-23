.pragma library

function isTelegram(id) {
    return /^org\.telegram\.desktop(?:\.|$)/i.test(id || "") || /^(telegram-desktop|telegramdesktop|64gram|io\.github\.tdesktop_x64\.tdesktop)$/i.test(id || "");
}
function mediaViewer(window) {
    const info = window.lastIpcObject || {};
    const title = (window.title || info.title || "").toLowerCase();
    const initial = (info.initialTitle || "").toLowerCase();
    return isTelegram(info.class || window.wayland?.appId) && [title, initial].some(t => t === "media viewer" || t === "visor multimedia");
}
function history(window) {
    const value = Number(window.lastIpcObject?.focusHistoryID);
    return Number.isFinite(value) && value >= 0 ? value : Infinity;
}
function choose(matches, active, parking, focusOrder) {
    function recent(window) {
        const address = (window.address || "").replace(/^0x/, "");
        const index = (focusOrder || []).findIndex(record => record.address.replace(/^0x/, "") === address && record.pid === window.lastIpcObject?.pid && (record.stableId === undefined || record.stableId === window.lastIpcObject?.stableId));
        return index < 0 ? Infinity : index;
    }
    function byFocus(a, b) {
        const first = recent(a), second = recent(b);
        if (first !== second)
            return first < second ? -1 : 1;
        return history(a) - history(b);
    }
    const visible = matches.filter(w => w.workspace?.name !== parking && w.lastIpcObject?.mapped !== false && !w.lastIpcObject?.hidden);
    if (!visible.length)
        return matches.find(w => w.workspace?.name === parking) || null;
    const index = visible.indexOf(active);
    const chosen = index < 0 ? visible.slice().sort(byFocus)[0] : visible[(index + 1) % visible.length];
    // Focus the media overlay itself; raising its parent covers the image/video.
    // Another account/process or workspace must retain its own activation order.
    const overlay = visible.filter(w => mediaViewer(w) && w.workspace?.name === chosen.workspace?.name && w.lastIpcObject?.pid === chosen.lastIpcObject?.pid).sort(byFocus)[0];
    return overlay || chosen;
}
