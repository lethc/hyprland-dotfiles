.pragma library

function unique(keys) {
    return keys.filter((key, index) => typeof key === "string" && key.length > 0 && keys.indexOf(key) === index);
}

// Keep missing tray entries in storage, so reconnecting restores their place.
function merge(saved, available) {
    const result = unique(saved.slice());
    const defaults = unique(available);
    for (let i = 0; i < defaults.length; ++i) {
        const key = defaults[i];
        if (result.includes(key))
            continue;
        let next = i + 1;
        while (next < defaults.length && !result.includes(defaults[next])) ++next;
        if (next < defaults.length)
            result.splice(result.indexOf(defaults[next]), 0, key);
        else
            result.push(key);
    }
    return result;
}

function arrange(saved, available) {
    return merge(saved, available).filter(key => available.includes(key));
}

function move(saved, available, key, before) {
    const result = merge(saved, available);
    if (!available.includes(key) || (before && (!available.includes(before) || before === key)))
        return result;
    result.splice(result.indexOf(key), 1);
    const index = before ? result.indexOf(before) : result.length;
    result.splice(index, 0, key);
    return result;
}
