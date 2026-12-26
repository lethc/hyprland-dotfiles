.pragma library
// The focus timer: sessions of work with a short rest after each one and a long
// one after `rounds`. Every function returns a new state; times are in
// milliseconds and lengths in minutes.

const MINUTE = 60000;
// A shorter session is not worth recording, like in TickTick.
const LEAST = 5 * MINUTE;
// After this long without sessions the rounds start again.
const STALE = 2 * 60 * MINUTE;
const LENGTHS = {work: 25, rest: 5, long: 15, rounds: 4};

function lengths(options) {
    const result = {};
    for (const key in LENGTHS) {
        const value = Number(options && options[key]);
        result[key] = value >= 1 && value <= 180 ? Math.round(value) : LENGTHS[key];
    }
    return result;
}
function idle(round, task, now) {
    return {phase: "idle", round: round || 1, task: task || null, startedAt: 0, endsAt: 0, length: 0, pausedAt: 0, paused: 0, stoppedAt: now || 0};
}
// Only a complete state read from disk is used.
function restore(value) {
    const numbers = ["round", "startedAt", "endsAt", "length", "pausedAt", "paused", "stoppedAt"];
    return value && ["idle", "work", "rest"].indexOf(value.phase) >= 0 && numbers.every(key => typeof value[key] === "number") ? value : idle();
}
function active(state) { return state.phase !== "idle"; }
function run(state, phase, length, now) {
    return Object.assign({}, state, {phase: phase, startedAt: now, endsAt: now + length * MINUTE, length: length * MINUTE, pausedAt: 0, paused: 0});
}
function start(state, options, now, task) {
    const round = now - state.stoppedAt > STALE ? 1 : state.round;
    return run(Object.assign({}, state, {round: round, task: task === undefined ? state.task : task}), "work", options.work, now);
}
function pause(state, now) {
    return active(state) && !state.pausedAt ? Object.assign({}, state, {pausedAt: now}) : state;
}
function resume(state, now) {
    if (!state.pausedAt) return state;
    const away = now - state.pausedAt;
    return Object.assign({}, state, {pausedAt: 0, paused: state.paused + away, endsAt: state.endsAt + away});
}
function remaining(state, now) {
    return active(state) ? Math.max(0, state.endsAt - (state.pausedAt || now)) : 0;
}
// The work done until `now`, to be recorded, or null.
function record(state, now) {
    if (state.phase !== "work") return null;
    const end = Math.min(state.pausedAt || now, state.endsAt);
    return end - state.startedAt - state.paused < LEAST ? null
        : {start: state.startedAt, end: end, pause: Math.round(state.paused / 1000), taskId: state.task ? state.task.id : ""};
}
// The end of the current phase, on its time or skipped: {state, record}.
function next(state, options, now) {
    if (state.phase === "work") {
        const long = state.round >= options.rounds;
        return {state: run(state, "rest", long ? options.long : options.rest, now), record: record(state, now)};
    }
    return {state: idle(state.round >= options.rounds ? 1 : state.round + 1, state.task, now), record: null};
}
function stop(state, now) {
    return {state: idle(state.round, state.task, now), record: record(state, now)};
}
// Everything that ended until `now`, also while the shell was not running:
// {state, records, ended: [{phase, at}]}.
function advance(state, options, now) {
    const result = {state: state, records: [], ended: []};
    while (active(result.state) && !result.state.pausedAt && result.state.endsAt <= now) {
        const at = result.state.endsAt, step = next(result.state, options, at);
        result.ended.push({phase: result.state.phase, at: at});
        if (step.record) result.records.push(step.record);
        result.state = step.state;
    }
    return result;
}
function seconds(record) { return Math.max(0, Math.round((record.end - record.start) / 1000) - record.pause); }

function digits(milliseconds) {
    const total = Math.ceil(milliseconds / 1000), rest = total % 60;
    return Math.floor(total / 60) + ":" + (rest < 10 ? "0" : "") + rest;
}
function total(seconds) {
    const minutes = Math.round(seconds / 60), hours = Math.floor(minutes / 60);
    return hours ? hours + " h" + (minutes % 60 ? " " + minutes % 60 + " min" : "") : minutes + " min";
}
