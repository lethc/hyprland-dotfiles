.pragma library

function groups(records) {
    const result = [];
    records.slice().sort((a,b) => a.rank-b.rank).forEach(record => {
        let group = result.find(g => g.id === record.id);
        if (!group) { group = {id:record.id, name:record.name, icon:record.icon, windows:[]}; result.push(group); }
        group.windows.push(record);
    });
    return result;
}
function step(index, direction, count) { return count ? (index + direction + count) % count : 0; }
function target(group, restore, windowIndex) {
    if (!group) return null;
    if (windowIndex >= 0) {
        const selected = group.windows[windowIndex];
        return selected && (!selected.minimized || restore) ? selected : null;
    }
    return (restore && group.windows.find(w => w.minimized)) || group.windows.find(w => !w.minimized) || null;
}

function entries(records, activeAddress, windowsOnly) {
    const apps = groups(records);
    if (!windowsOnly) return apps;
    const app = apps.find(g => g.windows.some(w => w.address === activeAddress));
    return app ? app.windows.map(w => ({id:app.id + ":" + w.address, name:w.title || app.name, icon:app.icon, windows:[w]})) : [];
}
