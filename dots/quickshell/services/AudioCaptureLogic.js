.pragma library
.import "AudioMixerLogic.js" as Mixer

// A link that feeds an application's recording stream. Like AudioMixerLogic.isPlayback, never
// read `properties` here: this picks what to track.
function isCapture(group) {
    const node = group?.target;
    return !!node && node.isStream && !node.isSink && !!node.audio;
}
function truthy(value) {
    return value === true || value === "true" || value === "1";
}
// Not somebody recording: the level meters of a mixer, and the inner end of a filter or loopback
// (noise suppression, echo cancelling), whose real listener has its own stream.
function isPlumbing(properties) {
    return truthy(properties["stream.monitor"]) || truthy(properties["resample.peaks"]) || !!properties["node.link-group"];
}
// What it hears: the sound of the computer (an output's monitor or another application), or a microphone.
function hears(source) {
    return source && (source.isSink || source.isStream) ? "system" : "microphone";
}
// Chromium calls its stream "Google Chrome input".
function name(node) {
    const props = node.properties || {};
    return String(props["application.name"] || props["application.process.binary"] || node.description || node.name || "").replace(/ input$/i, "");
}
// The page that listens, when the browser names its stream after it ("Meet"). Others use a fixed
// name, and an application that is not a browser may put a file or a device there.
function page(node) {
    const title = String(node.properties?.["media.name"] || "").trim();
    const fixed = /^(record ?stream|audio ?stream|audio ?callback ?driver|cubeb.*|.* input)$/i.test(title);
    return !Mixer.isBrowser([node]) || fixed || title.toLowerCase() === name(node).toLowerCase() ? "" : title;
}
// Adds to a list written as text, once.
function listed(list, item) {
    return !item || list.split(", ").includes(item) ? list : list + (list ? ", " : "") + item;
}
// The applications recording now, one entry each. `active` is PwLinkState.Active: a paused stream
// keeps its links, but no sound goes through them.
function recorders(groups, active) {
    const result = {};
    for (const group of groups) {
        if (!isCapture(group) || group.state !== active || !group.target.ready) continue;
        const node = group.target, props = node.properties || {};
        if (isPlumbing(props)) continue;
        const id = Mixer.appId(node), heard = hears(group.source), device = group.source?.description || group.source?.name || "";
        const entry = result[id] || (result[id] = {
            appId: id, appName: name(node), iconName: props["application.icon-name"] || "",
            desktopId: props["application.id"] || props["application.process.binary"] || props["application.name"] || "",
            process: String(props["application.process.binary"] || props["application.name"] || ""), pid: String(props["application.process.id"] || ""),
            microphone: false, system: false, devices: "", pages: ""
        });
        entry[heard] = true;
        entry.devices = listed(entry.devices, device);
        entry.pages = listed(entry.pages, page(node));
    }
    return Object.values(result).sort((a, b) => a.appName.localeCompare(b.appName));
}
