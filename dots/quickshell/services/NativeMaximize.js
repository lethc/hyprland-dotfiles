.pragma library

function request(data) {
    const parts = String(data).split(",");
    if (parts.length !== 5 || parts[0] !== "quickshell-snap" || !["maximize", "unmaximize", "toggle-maximize"].includes(parts[1])
        || !/^0x[0-9a-f]+$/i.test(parts[2]) || !/^[0-9]+$/.test(parts[3]) || !/^[0-9]+$/.test(parts[4])) return null;
    const pid = Number(parts[3]), stable = Number(parts[4]);
    if (!Number.isSafeInteger(pid) || pid <= 0 || !Number.isSafeInteger(stable) || stable <= 0) return null;
    return {action: parts[1], address: parts[2].toLowerCase(), expectedPid: pid, stableId: stable};
}
