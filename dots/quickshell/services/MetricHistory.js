.pragma library

// Missing samples remain gaps; never turn an unavailable reading into 0%.
function append(samples, reading, limit = 60) {
    const value = typeof reading === "number" && Number.isFinite(reading)
        ? Math.max(0, Math.min(100, reading)) : null;
    return samples.slice(-(limit - 1)).concat([value]);
}
