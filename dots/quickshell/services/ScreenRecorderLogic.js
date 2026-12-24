.pragma library

// What the recorder's state file says, whatever is in it.
function read(text) {
    let state = {};
    try {
        state = JSON.parse(text) || {};
    } catch (e) {}
    const phase = ["choosing", "starting", "recording", "paused", "saving"].includes(state.phase) ? state.phase : "idle";
    return {phase, last: typeof state.last === "string" ? state.last : "", before: Number(state.before) || 0, since: Number(state.since) || 0,
        area: state.area === true, output: String(state.output || ""), region: String(state.region || ""), sound: state.sound === true, microphone: state.microphone === true,
        keys: state.keys === true, clicks: state.clicks === true};
}
// Seconds of video so far. `now` in milliseconds, like Date.now().
function elapsed(state, now) {
    return Math.max(0, Math.floor(state.before + (state.phase === "recording" ? now / 1000 - state.since : 0)));
}
function clock(seconds) {
    const two = value => String(value).padStart(2, "0"), hours = Math.floor(seconds / 3600), minutes = Math.floor(seconds / 60) % 60;
    return (hours ? hours + ":" + two(minutes) : minutes) + ":" + two(seconds % 60);
}
// Text as wide as any time with as many digits, so that the bar does not move every second.
function widest(time) {
    return time.replace(/[0-9]/g, "0");
}
function options(text) {
    let saved = {};
    try {
        saved = JSON.parse(text) || {};
    } catch (e) {}
    // The microphone and what is typed are only for who asks for them.
    return {area: saved.area === true, sound: saved.sound !== false, microphone: saved.microphone === true, cursor: saved.cursor !== false,
        keys: saved.keys === true, clicks: saved.clicks === true};
}
function startArguments(options, output, colour, english) {
    return ["start", "--output", output, "--colour", colour].concat(["area", "sound", "microphone", "cursor", "keys", "clicks"].filter(name => options[name]).map(name => "--" + name), english ? ["--english"] : []);
}
