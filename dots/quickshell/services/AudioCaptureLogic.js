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
            microphone: false, system: false, devices: ""
        });
        entry[heard] = true;
        if (device && !entry.devices.split(", ").includes(device))
            entry.devices += (entry.devices ? ", " : "") + device;
    }
    return Object.values(result).sort((a, b) => a.appName.localeCompare(b.appName));
}
