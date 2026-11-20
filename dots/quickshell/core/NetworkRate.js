.pragma library

function format(bitsPerSecond) {
    if (!Number.isFinite(bitsPerSecond) || bitsPerSecond < 0)
        return "—";
    const units = ["bps", "Kbps", "Mbps", "Gbps", "Tbps"];
    let value = bitsPerSecond;
    let unit = 0;
    while (value >= 1000 && unit < units.length - 1) {
        value /= 1000;
        ++unit;
    }
    const decimals = unit > 0 && value < 100 ? 1 : 0;
    return value.toFixed(decimals).replace(/\.0$/, "") + " " + units[unit];
}

function ceiling(download, upload) {
    const peak = Math.max(1000, ...download, ...upload);
    const step = Math.pow(10, Math.floor(Math.log10(peak)));
    return ([1, 2, 5, 10].find(multiplier => multiplier * step >= peak) || 10) * step;
}
