.pragma library

function request(data) {
    const values = String(data).split(",");
    if (values.length !== 5 || values[0] !== "quickshell-dock" || values[1] !== "minimize"
        || !/^0x[0-9a-f]+$/i.test(values[2]) || !/^[0-9]+$/.test(values[3]) || !/^[0-9]+$/.test(values[4])) return null;
    const pid = Number(values[3]), stable = Number(values[4]);
    if (!Number.isSafeInteger(pid) || pid <= 0 || !Number.isSafeInteger(stable) || stable <= 0) return null;
    return {action: "minimize", address: values[2].toLowerCase(), expectedPid: pid, expectedStableId: stable};
}
function matches(info, value) {
    return !!info && Number(info.pid) === value.expectedPid
        && parseInt(info.stableId, 16) === value.expectedStableId;
}
function sameRequest(a, b) {
    return !!a && !!b && a.action === "minimize" && b.action === "minimize" && a.address === b.address
        && a.expectedPid === b.expectedPid && a.expectedStableId === b.expectedStableId;
}
