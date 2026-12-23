.pragma library

function isPlayback(node) {
    // For application streams, Pipewire's sink side is playback (sink-inputs).
    // Recording/source-output streams use the opposite direction.
    // Never read `properties` here: this picks the nodes to track, they only arrive once a node is
    // tracked, and dropping it at that moment crashes Quickshell 0.3.2.
    return !!node && node.isStream && node.isSink && !!node.audio;
}
// What the mixer lists: not a short system sound, such as the volume's.
function isListed(node) {
    return isPlayback(node) && node.ready && node.properties?.["media.role"] !== "Notification";
}
// Only the system volume row (device = true) may drive an output device;
// app rows stay limited to playback streams.
function adjustable(node) {
    return isPlayback(node) || (!!node && !node.isStream && node.isSink && !!node.audio);
}
function appId(node) {
    const props = node.properties || {};
    if (props["application.id"]) return "app:" + props["application.id"];
    if (props["application.process.binary"]) return "binary:" + props["application.process.binary"];
    if (props["application.name"]) return "name:" + props["application.name"];
    return "node:" + (props["object.serial"] || node.id);
}
function groups(nodes) {
    const result = {};
    for (const node of nodes) {
        if (!isListed(node)) continue;
        const id = appId(node), props = node.properties || {};
        if (!result[id]) result[id] = {
            appId: id,
            appName: props["application.name"] || node.description || node.name || "",
            iconName: props["application.icon-name"] || "",
            desktopId: props["application.id"] || props["application.process.binary"] || props["application.name"] || ""
        };
    }
    return Object.values(result).sort((a,b) => a.appName.localeCompare(b.appName));
}
// Browsers expose playback streams rather than tab IDs. Never use a title as
// identity: two different tabs can have the same title, and titles can change.
function streamId(node) {
    return "stream:" + (node.properties?.["object.serial"] || node.id);
}
function isBrowser(nodes) {
    return nodes.some(node => {
        const props = node?.properties || {};
        const identity = [props["application.id"], props["application.process.binary"], props["application.name"]].join(" ").toLowerCase();
        return /(^|[ ._/-])(firefox|zen|chromium|chrome|google-chrome|brave|vivaldi|opera|opera-gx|msedge|microsoft-edge|librewolf|waterfox|floorp|thorium|mullvad-browser)([- ._/]|$)/.test(identity);
    });
}
function streamEntries(nodes) {
    return nodes.filter(isListed)
        .map(node => ({appId: streamId(node),
            appName: node.properties?.["media.name"] || node.properties?.["media.title"] || ""}))
        .sort((a,b) => Number(a.appId.slice(7)) - Number(b.appId.slice(7)) || a.appId.localeCompare(b.appId));
}
function nodesForStream(nodes, id) {
    return nodes.filter(node => isPlayback(node) && node.ready && streamId(node) === id);
}
// The output volume is shown as amplitude, the scale of pw-volume. PipeWire's is its cube root
// (what wpctl and the applications' rows show): 0.52 there is 14 % here. Both end at 100 %.
function shown(volume, device) {
    return device ? Math.pow(volume, 3) : volume;
}
function percentage(nodes, device) {
    const usable = device ? adjustable : isPlayback;
    const valid = nodes.filter(node => usable(node) && node.ready && Number.isFinite(node.audio.volume));
    return valid.length ? Math.round(valid.reduce((sum,node) => sum+shown(node.audio.volume, device),0)/valid.length*100) : 0;
}
// The volume of an output device as the bars show it, or null while there is none.
function deviceStatus(node) {
    if (!node || !node.ready || !adjustable(node) || !Number.isFinite(node.audio.volume)) return null;
    return {percentage: percentage([node], true), muted: !!node.audio.muted};
}
// One step of the wheel, which stops at 100 %, or of the keys, which have no limit. A step up
// never lowers a volume already above it. False without an output to change.
function stepDevice(node, delta, limit) {
    const status = deviceStatus(node), top = limit || 100;
    if (!status) return false;
    if (delta < 0 || status.percentage < top)
        node.audio.volume = Math.cbrt(Math.max(0, Math.min(top, status.percentage + delta)) / 100);
    return true;
}
function allMuted(nodes, device) {
    const usable = device ? adjustable : isPlayback;
    const valid = nodes.filter(node => usable(node) && node.ready);
    return valid.length > 0 && valid.every(node => node.audio.muted);
}
function setPercentage(nodes, value, device) {
    const usable = device ? adjustable : isPlayback;
    if (!Number.isFinite(value)) return;
    const share = Math.max(0, Math.min(100, value))/100;
    const volume = device ? Math.cbrt(share) : share;
    for (const node of nodes) {
        if (usable(node) && node.ready) node.audio.volume = volume;
    }
}
function toggleMute(nodes, device) {
    const usable = device ? adjustable : isPlayback;
    const muted = !allMuted(nodes, device);
    for (const node of nodes) {
        if (usable(node) && node.ready) node.audio.muted = muted;
    }
}
// Only membership and labels enter the model, never live volume readings.
// Keep delegates alive as streams/volume change, including during a pointer grab.
function reconcile(model, entries) {
    for (let i=0;i<entries.length;++i) {
        let found=-1;
        for (let j=i;j<model.count;++j) if (model.get(j).appId===entries[i].appId) { found=j; break; }
        if (found<0) model.insert(i,entries[i]);
        else {
            if (found!==i) model.move(found,i,1);
            for (const key of Object.keys(entries[i]))
                if (model.get(i)[key]!==entries[i][key]) model.setProperty(i,key,entries[i][key]);
        }
    }
    if (model.count>entries.length) model.remove(entries.length,model.count-entries.length);
}
