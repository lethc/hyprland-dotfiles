.pragma library

function overlap(a, b) {
    return a[0] < b[0] + b[2] - 0.00001 && a[0] + a[2] > b[0] + 0.00001 && a[1] < b[1] + b[3] - 0.00001 && a[1] + a[3] > b[1] + 0.00001;
}

// Extra candidates are choices, not a reason to subdivide the chosen layout.
function remaining(anchor, baseZones, fixed) {
    const occupied = [anchor].concat((fixed || []).map(w => w.rect));
    return (baseZones || []).filter(rect => !occupied.some(other => overlap(rect, other)));
}

// Auto-fill only when there is no choice of either window or destination.
function automaticPlacement(context) {
    if (!context || context.candidates?.length !== 1) return null;
    const zones = remaining(context.anchorRect, context.baseZones, context.fixed);
    return zones.length === 1 ? {window: context.candidates[0], rect: zones[0]} : null;
}

// The placements of a choice: when it leaves a single window and a single zone, that
// window goes along, so that both move together.
function placements(context, window, rect) {
    const placed = Object.assign({}, window, {rect: rect});
    const last = automaticPlacement(Object.assign({}, context, {
        candidates: context.candidates.filter(other => other.address !== window.address),
        fixed: (context.fixed || []).concat([placed])
    }));
    return last ? [placed, Object.assign({}, last.window, {rect: last.rect})] : [placed];
}

// Center each row. Crowded zones scroll instead of making thumbnails illegible.
function thumbnails(count, width, height) {
    if (count < 1) return {height: 0, boxes: []};
    const padding = 20, gap = 12, usable = Math.max(1, width - padding * 2);
    const columns = Math.min(count, Math.max(1, Math.floor((usable + gap) / 172)));
    const cardWidth = Math.min(320, (usable - gap * (columns - 1)) / columns);
    const cardHeight = Math.min(218, Math.max(120, cardWidth * 0.65 + 30));
    const rows = Math.ceil(count / columns), contentHeight = rows * cardHeight + (rows - 1) * gap;
    const top = Math.max(padding, (height - contentHeight) / 2), boxes = [];
    for (let row = 0, index = 0; row < rows; ++row) {
        const inRow = Math.min(columns, count - index);
        const left = (width - inRow * cardWidth - (inRow - 1) * gap) / 2;
        for (let col = 0; col < inRow; ++col, ++index)
            boxes.push({x: left + col * (cardWidth + gap), y: top + row * (cardHeight + gap), width: cardWidth, height: cardHeight});
    }
    return {height: top + contentHeight + padding, boxes: boxes};
}
