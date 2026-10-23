.pragma library

function normalized(value) {
    return String(value || "").trim().toLowerCase();
}

function applicationId(record) {
    return normalized(record.desktopEntry).replace(/\.desktop$/, "");
}

function groupHistory(history) {
    // Older saved records have only appName. Reattach them when that name
    // identifies one desktop entry unambiguously; never merge two app IDs.
    const idsByName = {};
    history.forEach(record => {
        const name = normalized(record.appName);
        const id = applicationId(record);
        if (id) {
            const ids = idsByName[name] || (idsByName[name] = []);
            if (!ids.includes(id)) ids.push(id);
        }
    });
    const groups = [];
    const byKey = {};
    history.slice().sort((a, b) => b.timestamp - a.timestamp).forEach(record => {
        const name = normalized(record.appName);
        const ids = idsByName[name] || [];
        const id = applicationId(record) || (ids.length === 1 ? ids[0] : "");
        const key = id ? "desktop:" + id : "name:" + (name || "unknown");
        let group = byKey[key];
        if (!group) {
            group = {key: key, name: record.appName || "Notificaciones", items: []};
            byKey[key] = group;
            groups.push(group);
        }
        group.items.push(record);
    });
    return groups;
}
