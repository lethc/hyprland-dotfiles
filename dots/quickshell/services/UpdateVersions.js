.pragma library

function split(version) {
    const parts = /^(?:(\d+):)?(.*?)(?:-([^-]+))?$/.exec(String(version || ""));
    return {epoch: parts[1] || "", version: parts[2], release: parts[3] || ""};
}
// What changes from one version of a package to the next, to read it at a glance: {old, same, changed}.
//   4.3.2-1 -> 4.3.3-1    "4.3.2", "4.3.", "3"
//   2.3.11-1 -> 2.3.11-2  "2.3.11-1", "", "-2": the same program, packaged again
function change(from, to) {
    const before = split(from), after = split(to);
    if (before.epoch === after.epoch && before.version === after.version)
        return {old: before.version + (before.release ? "-" + before.release : ""), same: "", changed: after.release ? "-" + after.release : after.version};
    const name = parts => (before.epoch !== after.epoch && parts.epoch ? parts.epoch + ":" : "") + parts.version;
    const pieces = text => text.match(/[^.\-_+:~]+|[.\-_+:~]/g) || [];
    const older = pieces(name(before)), newer = pieces(name(after));
    let equal = 0;
    while (equal < newer.length - 1 && older[equal] === newer[equal])
        equal++;
    return {old: name(before), same: newer.slice(0, equal).join(""), changed: newer.slice(equal).join("")};
}
