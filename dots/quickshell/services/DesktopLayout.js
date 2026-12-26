.pragma library
// Pure desktop-grid helpers shared by the desktop surface and its tests.

var ICON_SIZES = [32, 48, 64, 80, 96];
var CATEGORIES = ["apps", "documents", "pictures", "videos", "music", "folders", "others"];
var DEFAULT_CATEGORIES = {apps: false, documents: true, pictures: true, videos: true, music: true, folders: true, others: false};
var MARGIN = 8;
var COLLECTION_HEADER = 34;
var COLLECTION_PADDING = 8;
var COLLECTION_GAP = 10;
var COLLECTION_COLUMNS = 5;

function iconSize(index) {
    const i = Math.max(0, Math.min(ICON_SIZES.length - 1, Math.round(Number(index))));
    return ICON_SIZES[isNaN(i) ? 1 : i];
}
function cell(index) {
    const size = iconSize(index);
    // Rows as tight as Deepin's: two label lines fit below the icon, and a
    // 1080p monitor holds nine rows at the default size.
    return {w: Math.max(88, size + 46), h: size + 64, icon: size};
}
function grid(width, height, c) {
    return {
        cols: Math.max(1, Math.floor((width - 2 * MARGIN) / c.w)),
        rows: Math.max(1, Math.floor((height - 2 * MARGIN) / c.h))
    };
}
function cellRect(col, row, c) {
    return {x: MARGIN + col * c.w, y: MARGIN + row * c.h, w: c.w, h: c.h};
}
function cellAt(x, y, c, dims) {
    return {
        col: Math.max(0, Math.min(dims.cols - 1, Math.floor((x - MARGIN) / c.w))),
        row: Math.max(0, Math.min(dims.rows - 1, Math.floor((y - MARGIN) / c.h)))
    };
}
function key(col, row) { return col + ":" + row; }

// QML's localeCompare ignores Intl options: compare digit runs numerically here.
function naturalCompare(a, b) {
    const x = String(a).toLocaleLowerCase().match(/\d+|\D+/g) || [];
    const y = String(b).toLocaleLowerCase().match(/\d+|\D+/g) || [];
    for (let i = 0; i < Math.min(x.length, y.length); ++i) {
        const dx = /^\d/.test(x[i]), dy = /^\d/.test(y[i]);
        let value;
        if (dx && dy) value = Number(x[i]) - Number(y[i]) || x[i].length - y[i].length;
        else value = x[i].localeCompare(y[i]);
        if (value) return value < 0 ? -1 : 1;
    }
    return x.length - y.length || String(a).localeCompare(String(b));
}

function compare(a, b, sort) {
    // Folders stay first, as in the Deepin and Windows desktops.
    if (a.dir !== b.dir) return a.dir ? -1 : 1;
    const byName = naturalCompare(a.label || a.name, b.label || b.name);
    let value = 0;
    if (sort === "mtime") value = (b.mtime || 0) - (a.mtime || 0);
    else if (sort === "ctime") value = (b.ctime || 0) - (a.ctime || 0);
    else if (sort === "size") value = (b.size || 0) - (a.size || 0);
    else if (sort === "type") {
        const ea = a.dir ? "" : String(a.name).split(".").slice(1).pop() || "";
        const eb = b.dir ? "" : String(b.name).split(".").slice(1).pop() || "";
        value = (a.kind || "").localeCompare(b.kind || "") || ea.localeCompare(eb);
    }
    return value || byName;
}
function sorted(items, sort) {
    return items.slice().sort((a, b) => compare(a, b, sort));
}

// Column-major order, preserving `order` and appending unknown names sorted.
function ordered(items, order, sort) {
    const byName = {};
    for (const item of items) byName[item.name] = item;
    const result = [];
    const seen = {};
    for (const name of order || []) {
        if (byName[name] && !seen[name]) { result.push(byName[name]); seen[name] = true; }
    }
    for (const item of sorted(items, sort)) if (!seen[item.name]) result.push(item);
    return result;
}

function sequential(index, dims) {
    return {col: Math.floor(index / dims.rows), row: index % dims.rows};
}

function nextFree(occupied, dims, start) {
    const total = dims.cols * dims.rows;
    for (let i = start || 0; i < total; ++i) {
        const p = sequential(i, dims);
        if (!occupied[key(p.col, p.row)]) return p;
    }
    // Overflow: continue off the visible grid instead of stacking icons.
    let i = total;
    while (occupied[key(Math.floor(i / dims.rows), i % dims.rows)]) ++i;
    return sequential(i, dims);
}

// Nearest free visible cell to `target` (Chebyshev rings, then column-major).
function nearestFree(occupied, dims, target) {
    const limit = Math.max(dims.cols, dims.rows);
    for (let r = 0; r <= limit; ++r) {
        let best = null;
        for (let dc = -r; dc <= r; ++dc) {
            for (let dr = -r; dr <= r; ++dr) {
                if (Math.max(Math.abs(dc), Math.abs(dr)) !== r) continue;
                const col = target.col + dc, row = target.row + dr;
                if (col < 0 || row < 0 || col >= dims.cols || row >= dims.rows) continue;
                if (occupied[key(col, row)]) continue;
                const distance = dc * dc + dr * dr;
                if (!best || distance < best.distance || (distance === best.distance && (col < best.col || (col === best.col && row < best.row))))
                    best = {col: col, row: row, distance: distance};
            }
        }
        if (best) return {col: best.col, row: best.row};
    }
    return nextFree(occupied, dims, 0);
}

// Returns {cells: {name: {col,row}}, positions: {name: [col,row]}} for every item.
// `blocked` holds the cells something else covers (the countdown widget): an
// icon saved there moves to a free cell and returns when the cell is free.
function arrange(items, positions, order, autoArrange, dims, sort, blocked) {
    const cells = {};
    const next = {};
    if (autoArrange) {
        const list = ordered(items, order, sort);
        const used = Object.assign({}, blocked || {});
        for (let i = 0; i < list.length; ++i) {
            const p = nextFree(used, dims, 0);
            used[key(p.col, p.row)] = list[i].name;
            cells[list[i].name] = p;
            next[list[i].name] = [cells[list[i].name].col, cells[list[i].name].row];
        }
        return {cells: cells, positions: next};
    }
    const occupied = Object.assign({}, blocked || {});
    const pending = [];
    for (const item of ordered(items, order, sort)) {
        const saved = positions ? positions[item.name] : null;
        if (Array.isArray(saved) && saved[0] >= 0 && saved[1] >= 0 && saved[0] < dims.cols && saved[1] < dims.rows && !occupied[key(saved[0], saved[1])]) {
            cells[item.name] = {col: saved[0], row: saved[1]};
            occupied[key(saved[0], saved[1])] = item.name;
        } else pending.push(item);
    }
    for (const item of pending) {
        const p = nextFree(occupied, dims, 0);
        cells[item.name] = p;
        occupied[key(p.col, p.row)] = item.name;
    }
    for (const name in cells) next[name] = [cells[name].col, cells[name].row];
    return {cells: cells, positions: next};
}

// Free placement: keep the dragged group's shape relative to `anchor`.
function moveFree(cells, names, anchor, target, dims, blocked) {
    const moving = {};
    for (const name of names) moving[name] = true;
    const occupied = Object.assign({}, blocked || {});
    for (const name in cells) if (!moving[name]) occupied[key(cells[name].col, cells[name].row)] = name;
    const origin = cells[anchor] || null;
    const result = {};
    for (const name in cells) if (!moving[name]) result[name] = [cells[name].col, cells[name].row];
    // Anchor first so it lands exactly under the pointer.
    const list = names.slice().sort((a, b) => (a === anchor ? -1 : b === anchor ? 1 : 0));
    let sequence = 0;
    for (const name of list) {
        let desired;
        if (origin && cells[name]) desired = {col: target.col + cells[name].col - origin.col, row: target.row + cells[name].row - origin.row};
        else {
            // Items without a grid cell (from a collection) follow column-major from the target.
            const index = target.col * dims.rows + target.row + sequence++;
            desired = sequential(index, dims);
        }
        desired.col = Math.max(0, Math.min(dims.cols - 1, desired.col));
        desired.row = Math.max(0, Math.min(dims.rows - 1, desired.row));
        const p = occupied[key(desired.col, desired.row)] ? nearestFree(occupied, dims, desired) : desired;
        occupied[key(p.col, p.row)] = name;
        result[name] = [p.col, p.row];
    }
    return result;
}

// The grid cells under a rectangle, as {key: true}.
function cellsUnder(rect, c, dims) {
    const result = {};
    if (!rect) return result;
    for (let col = 0; col < dims.cols; ++col)
        for (let row = 0; row < dims.rows; ++row)
            if (intersects(rect, cellRect(col, row, c))) result[key(col, row)] = true;
    return result;
}

// The place of a cell in the auto-arranged order, which skips blocked cells.
function orderAt(target, dims, blocked) {
    const index = target.col * dims.rows + target.row;
    let skipped = 0;
    for (let i = 0; i < index; ++i) {
        const p = sequential(i, dims);
        if (blocked && blocked[key(p.col, p.row)]) ++skipped;
    }
    return index - skipped;
}

// Auto-arrange: move the dragged names to the drop index in the visible order.
function moveAuto(order, names, index) {
    const moving = {};
    for (const name of names) moving[name] = true;
    let before = 0;
    for (let i = 0; i < Math.min(index, order.length); ++i) if (moving[order[i]]) ++before;
    const rest = order.filter(name => !moving[name]);
    const at = Math.max(0, Math.min(rest.length, index - before));
    return rest.slice(0, at).concat(names, rest.slice(at));
}

function enabledCategories(settings) {
    const chosen = Object.assign({}, DEFAULT_CATEGORIES, settings && settings.categories || {});
    return CATEGORIES.filter(id => chosen[id] === true);
}

// Split items between collections and the free desktop grid.
function partition(items, settings) {
    const organized = !!(settings && settings.organized);
    const excluded = {};
    for (const name of (settings && settings.excluded) || []) excluded[name] = true;
    const groups = {};
    const loose = [];
    const enabled = organized ? enabledCategories(settings) : [];
    for (const item of items) {
        if (organized && enabled.includes(item.kind) && !excluded[item.name]) (groups[item.kind] = groups[item.kind] || []).push(item);
        else loose.push(item);
    }
    const collections = enabled.filter(id => groups[id] && groups[id].length).map(id => ({id: id, items: groups[id]}));
    return {collections: collections, loose: loose};
}

// Collections stack in columns from the right edge, splitting the height.
function collectionLayout(collections, width, height, c, collapsed) {
    const colWidth = Math.min(Math.max(c.w * 2 + 2 * COLLECTION_PADDING, Math.floor(width * .42)), COLLECTION_COLUMNS * c.w + 2 * COLLECTION_PADDING);
    const perRow = Math.max(1, Math.floor((colWidth - 2 * COLLECTION_PADDING) / c.w));
    const available = height - 2 * MARGIN;
    const columns = [];
    let current = [], used = 0;
    for (const entry of collections) {
        const folded = !!(collapsed && collapsed[entry.id]);
        const rows = Math.ceil(entry.items.length / perRow);
        const min = folded ? COLLECTION_HEADER : COLLECTION_HEADER + c.h + COLLECTION_PADDING;
        const want = folded ? COLLECTION_HEADER : COLLECTION_HEADER + rows * c.h + COLLECTION_PADDING;
        const need = min + (current.length ? COLLECTION_GAP : 0);
        if (current.length && used + need > available) { columns.push(current); current = []; used = 0; }
        current.push({id: entry.id, min: min, want: want, count: entry.items.length});
        used += min + (current.length > 1 ? COLLECTION_GAP : 0);
    }
    if (current.length) columns.push(current);
    const rects = [];
    for (let ci = 0; ci < columns.length; ++ci) {
        const column = columns[ci];
        const x = width - MARGIN - (ci + 1) * colWidth - ci * COLLECTION_GAP;
        let spare = available - column.reduce((s, e) => s + e.min, 0) - COLLECTION_GAP * (column.length - 1);
        const heights = column.map(e => e.min);
        // Share spare height between collections that still want more rows.
        for (let pass = 0; pass < 8 && spare > 0.5; ++pass) {
            const hungry = column.map((e, i) => i).filter(i => heights[i] < column[i].want);
            if (!hungry.length) break;
            const share = spare / hungry.length;
            for (const i of hungry) {
                const add = Math.min(share, column[i].want - heights[i]);
                heights[i] += add;
                spare -= add;
            }
        }
        let y = MARGIN;
        for (let i = 0; i < column.length; ++i) {
            rects.push({id: column[i].id, x: x, y: y, w: colWidth, h: Math.floor(heights[i]), perRow: perRow});
            y += Math.floor(heights[i]) + COLLECTION_GAP;
        }
    }
    const left = rects.length ? Math.min.apply(null, rects.map(r => r.x)) : width;
    return {rects: rects, freeWidth: Math.max(c.w + 2 * MARGIN, left - COLLECTION_GAP)};
}

function intersects(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Keep a ListModel of {name} rows in step with `names`, reusing rows so
// delegates (and their loaded thumbnails and scroll state) survive updates.
function syncNames(model, names) {
    const wanted = {};
    for (let i = 0; i < names.length; ++i) wanted[names[i]] = true;
    for (let i = model.count - 1; i >= 0; --i)
        if (!wanted[model.get(i).name]) model.remove(i);
    for (let i = 0; i < names.length; ++i) {
        if (i < model.count && model.get(i).name === names[i]) continue;
        let found = -1;
        for (let j = i + 1; j < model.count; ++j)
            if (model.get(j).name === names[i]) { found = j; break; }
        if (found >= 0) model.move(found, i, 1);
        else model.insert(i, {name: names[i]});
    }
}
