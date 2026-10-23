.pragma library

function soundFor(n, quiet, mutedSources, customSounds, defaultSound, mutedScriptTitles, mutedSystemSources) {
    const hints = n.hints || {};
    const silent = hints["suppress-sound"];
    if (quiet || n.lastGeneration || silent === true || silent === 1 || silent === "true") return "";
    const senders = [n.appName, n.desktopEntry, hints["desktop-entry"]]
        .filter(Boolean).map(value => String(value).trim().toLowerCase());
    if ((mutedSystemSources || []).some(name => senders.includes(name.toLowerCase()))) return "";
    // Match only the script's generic notify-send source and exact titles,
    // leaving other notify-send messages (including Time) audible.
    if (String(n.appName || "").toLowerCase() === "notify-send"
        && (mutedScriptTitles || []).includes(n.summary)) return "";
    // Browsers may identify a website in the title or origin hint instead
    // of appName. Avoid matching ordinary message text against app names.
    const identity = [n.appName, n.desktopEntry, n.appIcon, n.summary];
    Object.keys(hints).forEach(key => {
        if (/origin|desktop|app|source|url/i.test(key) && typeof hints[key] === "string") identity.push(hints[key]);
    });
    const source = identity.filter(Boolean).join("\n").toLowerCase();
    // Some web clients include their origin only in the notification body.
    const webOrigin = /\b(?:web\.)?whatsapp\.com\b/i.test(n.body || "");
    if (webOrigin || mutedSources.some(name => source.includes(name.toLowerCase()))) return "";
    const match = Object.keys(customSounds).find(name => source.includes(name.toLowerCase()));
    return match ? customSounds[match] : defaultSound;
}
