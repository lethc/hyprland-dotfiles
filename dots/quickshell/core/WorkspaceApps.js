.pragma library

// The applications a workspace shows beside its numeral: each once, in window order, and at
// most `limit`; the rest are only counted. One left over is shown rather than counted.
function summary(ids, limit) {
    const apps = ids.filter((id, index) => !!id && ids.indexOf(id) === index);
    if (apps.length <= limit + 1)
        return {shown: apps, more: 0};
    return {shown: apps.slice(0, limit), more: apps.length - limit};
}
