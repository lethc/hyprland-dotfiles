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

// Each bar keeps its own list: "right" (top bar), "left" (top bar) and "i3" (bottom i3bar).
function fieldFor(side) {
    return side === "left" ? "leftOrder" : side === "i3" ? "i3Order" : "order";
}

// Optional output overrides preserve the existing global arrangement as fallback.
function validMonitors(profiles) {
    return profiles===undefined || !!profiles && typeof profiles==="object" && !Array.isArray(profiles)
        && Object.entries(profiles).every(([output,value])=>!!output && value && typeof value==="object" && !Array.isArray(value)
            && ["leftOrder","order","i3Order"].every(field=>value[field]===undefined || Array.isArray(value[field]) && value[field].every(key=>typeof key==="string" && key.length>0) && unique(value[field]).length===value[field].length));
}
function outputOrder(snapshot,output,side) {
    const field=fieldFor(side);
    return snapshot.monitorOrders?.[output]?.[field];
}
function moveOutput(snapshot,output,side,keys,key,before) {
    const field=fieldFor(side);
    const saved=outputOrder(snapshot,output,side) || snapshot[field] || [];
    const value=Object.assign({},snapshot.monitorOrders?.[output],{[field]:move(saved,keys,key,before)});
    return Object.assign({},snapshot.monitorOrders,{[output]:value});
}
