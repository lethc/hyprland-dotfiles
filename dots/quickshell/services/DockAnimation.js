.pragma library

function restoreOutput(record, client, workspaces, monitors) {
    const workspace = workspaces.find(w => w.name === record?.workspace);
    const workspaceOutput = workspace?.monitor?.name;
    if (workspaceOutput && monitors.some(m => m.name === workspaceOutput)) return workspaceOutput;
    const name = record?.geometry?.monitorName;
    if (name && monitors.some(m => m.name === name)) return name;
    return monitors.find(m => m.id === (record?.monitor ?? client.monitor))?.name || "";
}
function localRect(client, monitor) {
    const at = client?.at, size = client?.size;
    // Quickshell exposes IPC vectors as Qt sequences, not JavaScript Arrays.
    if (!monitor || at?.length !== 2 || size?.length !== 2) return null;
    const values = [Number(at[0]),Number(at[1]),Number(size[0]),Number(size[1])];
    if (!values.every(Number.isFinite) || values[2] <= 0 || values[3] <= 0) return null;
    return {x:values[0]-monitor.x,y:values[1]-monitor.y,width:values[2],height:values[3]};
}

// Persisted origin keys retain minimization order across IPC refreshes/reloads.
function orderedThumbnails(items, addresses) {
    return items.slice().sort((a, b) => addresses.indexOf(a.address) - addresses.indexOf(b.address));
}
function visibleThumbnails(items, pending, limit) {
    // Reserve the new window's real slot before the compositor parks it. Keep
    // the same slot when IPC reports that window, with no duplicate thumbnail.
    let result = items.slice();
    if (pending) {
        const actual = result.find(item => item.id === pending.id);
        result = result.filter(item => item.id !== pending.id);
        result.push(actual || pending);
    }
    // Keep the newest thumbnail visible even when the overflow menu is needed.
    return result.slice(-Math.max(1, limit));
}
function targetIndex(entries, windowId, appId, anchorId, restoring) {
    if (!restoring)
        return entries.findIndex(item => item.kind === "minimized" && item.id === windowId);
    let index = anchorId ? entries.findIndex(item => item.id === anchorId) : -1;
    if (index < 0)
        index = entries.findIndex(item => item.kind === "app" && item.appId === appId);
    if (index < 0)
        index = entries.findIndex(item => item.id === windowId);
    if (index < 0)
        index = entries.findIndex(item => item.kind === "downloads");
    return index;
}

// Copy role values: a ListModel's QObject wrapper becomes null on removal,
// while child delegates still evaluate their final bindings during teardown.
function entrySnapshot(entry) {
    return {
        kind: entry?.kind || "", id: entry?.id || "", appId: entry?.appId || "",
        name: entry?.name || "", icon: entry?.icon || "", captureSource: entry?.captureSource || null,
        address: entry?.address || "", pid: entry?.pid || 0,
        running: !!entry?.running, active: !!entry?.active, count: entry?.count || 0
    };
}
function reconcileEntries(slotModel, entries) {
    // Preserve each thumbnail's capture/delegate when unrelated app state
    // changes; replacing the whole array starts a new export for every one.
    for (let i = 0; i < entries.length; ++i) {
        const entry = entrySnapshot(entries[i]);
        let found = -1;
        for (let j = i; j < slotModel.count; ++j) {
            if (slotModel.get(j).id === entry.id) {
                found = j;
                break;
            }
        }
        if (found < 0) {
            slotModel.insert(i, entry);
        } else {
            if (found !== i)
                slotModel.move(found, i, 1);
            const current = slotModel.get(i);
            for (const key of Object.keys(entry)) {
                if (current[key] !== entry[key])
                    slotModel.setProperty(i, key, entry[key]);
            }
        }
    }
    if (slotModel.count > entries.length)
        slotModel.remove(entries.length, slotModel.count - entries.length);
}

function decorationData(value) {
    if (!value || ![value.x, value.y, value.width, value.height].every(Number.isFinite)
        || value.width < 1 || value.width > 8192 || value.height < 1 || value.height > 512
        || Math.abs(value.x) > 8192 || value.y > 0 || value.y < -512
        || typeof value.image !== "string" || !value.image.startsWith("data:image/png;base64,")
        || value.image.length > 2*1024*1024) return null;
    return value;
}
function frameRect(client, decoration) {
    if (!decoration) return {x:client.x,y:client.y,width:client.width,height:client.height};
    const left = Math.min(0, decoration.x), top = Math.min(0, decoration.y);
    return {x:client.x+left, y:client.y+top,
        width:Math.max(client.width, decoration.x+decoration.width)-left,
        height:Math.max(client.height, decoration.y+decoration.height)-top};
}
