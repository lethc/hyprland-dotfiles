.pragma library

var nativeBar = ["vpn","bluetooth","sunset","battery","ram","disk","cpu","network-speed","record","updates","theme","power","volume","network","settings","clock","presentation"];
// Native slot identities remain stable when optional controls are added again.
var barDefaults = ["sunset","vpn","ram","disk","cpu","network-speed","record","updates","volume","battery","bluetooth","network","settings","clock"];
var panelDefaults = ["account","power","network","microphone","media","vpn","notifications","brightness","volume","theme","colour-mode","lock","language","system","presentation","stage"];
var defaultShapes = {system:"pill"};
// Widths of 1, 2 (pill and square), 3 and 4 of the four panel columns.
var shapes = ["circle","square","pill","triple","wide"];
function barKey(id) { return nativeBar.includes(id) ? id : "cc:" + id; }
function controlId(key) { return key.startsWith("cc:") ? key.slice(3) : key; }
function location(snapshot,id) {
    const saved=snapshot.controls?.[id]?.location;
    if (["panel","bar","both","gallery"].includes(saved)) return saved;
    return panelDefaults.includes(id) ? (barDefaults.includes(id) ? "both" : "panel") : barDefaults.includes(id) ? "bar" : "gallery";
}
function inPlace(snapshot,id,place) { const l=location(snapshot,id);return l===place || l==="both"; }
function shape(snapshot,id,meta) {
    const value=snapshot.controls?.[id]?.shape || defaultShapes[id] || meta?.shape || (["app","player"].includes(meta?.kind) ? "square" : meta?.kind === "audio" ? "wide" : "circle");
    return shapes.includes(value) ? value : "circle";
}
// The account tile arrived after orders had been saved: it leads, with power
// beside it, until either is moved. The recorder did too: it goes before the updates.
function seeded(snapshot,place) {
    if(place!=="panel"){
        const bar=snapshot.barOrder || barDefaults, updates=bar.indexOf("updates");
        return bar.includes("record") || updates<0 ? bar : bar.slice(0,updates).concat("record",bar.slice(updates));
    }
    const saved=snapshot.order || panelDefaults;
    return saved.includes("account") ? saved : ["account","power"].concat(saved.filter(id=>id!=="power"));
}
function order(snapshot,ids,place) {
    const saved=seeded(snapshot,place);
    return [...new Set(saved.concat(ids))].filter(id=>ids.includes(id) && inPlace(snapshot,id,place));
}
function configure(snapshot,id,patch,meta) {
    const old=snapshot.controls?.[id] || {};
    const next=Object.assign({},old,patch);
    if (!["panel","bar","both","gallery"].includes(next.location || location(snapshot,id))) return null;
    if (next.shape && !shapes.includes(next.shape)) return null;
    const controls=Object.assign({},snapshot.controls,{[id]:next});
    const remembered=Object.assign({},snapshot.remembered);
    if (meta) remembered[id]={id,name:meta.name,icon:meta.icon,category:meta.category,kind:meta.kind,shape:meta.shape || shape(snapshot,id,meta)};
    return Object.assign({},snapshot,{version:1,controls,remembered});
}
function move(snapshot,id,place,before,meta) {
    let next=configure(snapshot,id,{location:place},meta);
    if (!next) return null;
    const field=place==="panel" ? "order" : "barOrder";
    const values=[...new Set(seeded(next,place).concat([id]))].filter(value=>value!==id);
    const index=before ? values.indexOf(before) : -1;
    values.splice(index<0 ? values.length : index,0,id);
    next[field]=values;
    return next;
}
function pack(items,width) {
    const gap=8, columns=4, cell=(width-gap*3)/columns, occupied=[], boxes=[];
    for (const item of items) {
        const w=item.shape==="wide" ? 4 : item.shape==="triple" ? 3 : ["square","pill"].includes(item.shape) ? 2 : 1;
        const h=item.shape==="square" ? 2 : 1;
        let row=0,col=0,found=false;
        while (!found) {
            for(col=0;col<=columns-w;col++) {
                let fits=true;
                for(let y=row;y<row+h;y++)for(let x=col;x<col+w;x++)if(occupied[y]?.[x])fits=false;
                if(fits){found=true;break;}
            }
            if(!found)row++;
        }
        for(let y=row;y<row+h;y++){if(!occupied[y])occupied[y]=[];for(let x=col;x<col+w;x++)occupied[y][x]=true;}
        boxes.push({id:item.id,x:col*(cell+gap),y:row*(cell+gap),width:w*cell+(w-1)*gap,height:h*cell+(h-1)*gap});
    }
    return {boxes,height:occupied.length ? occupied.length*(cell+gap)-gap : 0};
}
function contains(rect,x,y) { return rect && rect.width>0 && rect.height>0 && x>=rect.x && y>=rect.y && x<rect.x+rect.width && y<rect.y+rect.height; }
function dropTarget(regions,x,y) {
    for(const output of Object.keys(regions))if(contains(Object.assign({},regions[output].bar,{height:regions[output].bar?.dropHeight||regions[output].bar?.height||0}),x,y))return {place:"bar",output};
    for(const output of Object.keys(regions))if(contains(regions[output].panel,x,y))return {place:"panel",output};
    return {place:"gallery",output:""};
}
// The same controls with one of them, or a new one, ahead of another; last when `before` is "".
function placed(items,item,before) {
    const values=items.filter(other=>other.id!==item.id), index=values.findIndex(other=>other.id===before);
    values.splice(index<0 ? values.length : index,0,item);
    return values;
}
// Where a control carried over the grid would land: of the places it can take, the one closest to
// the pointer and, among equals, the one that moves the fewest of the others.
function landing(items,width,item,x,y) {
    const resting={};
    pack(items,width).boxes.forEach(box=>resting[box.id]=box);
    const own=items.findIndex(other=>other.id===item.id), ids=items.map(other=>other.id).filter(id=>id!==item.id).concat("");
    let best=null;
    // Its own place goes first: another one that looks the same must not change the order.
    for(const before of own<0 ? ids : [ids[own]].concat(ids)) {
        const boxes=pack(placed(items,item,before),width).boxes, box=boxes.find(b=>b.id===item.id);
        const away=Math.hypot(x-box.x-box.width/2,y-box.y-box.height/2);
        const moved=boxes.filter(b=>b.x!==resting[b.id]?.x || b.y!==resting[b.id]?.y).length;
        if(!best || away<best.away-.5 || away<best.away+.5 && moved<best.moved)best={before,box,away,moved};
    }
    return {before:best.before,box:best.box};
}
// Puts a control in the panel, also counting the ones there whose place was never saved.
function enterPanel(snapshot,panelIds,id,before,meta) {
    const whole=[...new Set(seeded(snapshot,"panel").concat(panelIds))];
    return move(Object.assign({},snapshot,{order:whole}),id,"panel",before,meta);
}
function resizeShape(width,height,unit) {
    const columns=Math.max(1,Math.round((width+8)/(unit+8)));
    const rows=Math.max(1,Math.round((height+8)/(unit+8)));
    return rows>=2&&columns>=2 ? "square" : columns>=4 ? "wide" : columns>=3 ? "triple" : columns>=2 ? "pill" : "circle";
}
function valid(snapshot) {
    if(!snapshot || snapshot.version!==1 || !snapshot.controls || typeof snapshot.controls!=="object" || Array.isArray(snapshot.controls))return false;
    if(["order","barOrder"].some(key=>snapshot[key]!==undefined&&(!Array.isArray(snapshot[key])||!snapshot[key].every(id=>typeof id==="string"))))return false;
    if(Object.values(snapshot.controls).some(c=>!c || typeof c!=="object" || c.location!==undefined&&!["panel","bar","both","gallery"].includes(c.location) || c.shape!==undefined&&!shapes.includes(c.shape)))return false;
    if(snapshot.remembered!==undefined && (!snapshot.remembered || typeof snapshot.remembered!=="object" || Array.isArray(snapshot.remembered)))return false;
    if(snapshot.monitorBars!==undefined && (!snapshot.monitorBars || typeof snapshot.monitorBars!=="object" || Array.isArray(snapshot.monitorBars)
        || Object.entries(snapshot.monitorBars).some(([output,ids])=>!output || !Array.isArray(ids) || ids.some(id=>typeof id!=="string" || !id) || new Set(ids).size!==ids.length)))return false;
    return Object.entries(snapshot.remembered||{}).every(([id,c])=>c && c.id===id && typeof c.name==="string" && typeof c.icon==="string" && typeof c.category==="string" && ["system","app","audio","player"].includes(c.kind));
}

// Optional per-output control bars. Old snapshots retain their global defaults.
function monitorIds(snapshot,output,fallback) {
    return Object.prototype.hasOwnProperty.call(snapshot.monitorBars || {},output) ? snapshot.monitorBars[output].slice() : fallback.slice();
}
function monitorMove(snapshot,output,id,before,enabled,fallback) {
    if(typeof output!=="string" || !output || output.length>256 || typeof id!=="string" || !id)return null;
    const original=monitorIds(snapshot,output,fallback);
    if(enabled && before===id && original.includes(id))return snapshot;
    const values=original.filter(value=>value!==id);
    if(enabled){const index=before?values.indexOf(before):-1;values.splice(index<0?values.length:index,0,id);}
    return Object.assign({},snapshot,{version:1,monitorBars:Object.assign({},snapshot.monitorBars,{[output]:values})});
}
function monitorOrder(snapshot,output,keys) {
    const saved=snapshot.monitorBars?.[output];
    if(!saved)return keys;
    const pending=saved.map(barKey).filter(key=>keys.includes(key));
    return keys.map(key=>saved.includes(controlId(key))?pending.shift():key);
}
function resetMonitor(snapshot,output) {
    if(!Object.prototype.hasOwnProperty.call(snapshot.monitorBars || {},output))return null;
    const monitorBars=Object.assign({},snapshot.monitorBars);delete monitorBars[output];
    return Object.assign({},snapshot,{monitorBars});
}
