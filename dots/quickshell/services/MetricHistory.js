.pragma library

// Missing samples remain gaps; never turn an unavailable reading into zero.
function append(samples, reading, limit = 60, maximum = 100) {
    const value = typeof reading === "number" && Number.isFinite(reading)
        ? Math.max(0, Math.min(maximum, reading)) : null;
    return samples.slice(-(limit - 1)).concat([value]);
}
