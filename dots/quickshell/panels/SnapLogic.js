.pragma library

function picker(width, count) {
    const w = Math.min(820, width - 32);
    return {x: (width-w)/2, y: 40, width: w, height: 124, cardWidth: (w-32-(count-1)*10)/count};
}
function zoneBox(zone, width, height, gap) {
    const left = zone[0] > 0 ? gap/2 : 0;
    const top = zone[1] > 0 ? gap/2 : 0;
    const right = zone[0]+zone[2] < 0.999 ? gap/2 : 0;
    const bottom = zone[1]+zone[3] < 0.999 ? gap/2 : 0;
    return {x: zone[0]*width+left, y: zone[1]*height+top, width: zone[2]*width-left-right, height: zone[3]*height-top-bottom};
}
function hit(layouts, width, x, y) {
    if (!layouts.length) return null;
    const p = picker(width,layouts.length);
    const ty = y-p.y-30-4;
    if (ty < 0 || ty > 50) return null;
    for (let i=0; i<layouts.length; ++i) {
        const tx = x-p.x-16-i*(p.cardWidth+10)-4;
        if (tx < 0 || tx > p.cardWidth-8) continue;
        for (let j=0; j<layouts[i].zones.length; ++j) {
            const r = zoneBox(layouts[i].zones[j],p.cardWidth-8,50,3);
            if (tx >= r.x && tx <= r.x+r.width && ty >= r.y && ty <= r.y+r.height) return {layout:i,zone:j};
        }
    }
    return null;
}
// Resolve the complete zone by geometry, independent of ordering or labels.
function complete(layouts) {
    for (let i=0;i<layouts.length;++i) {
        const zones=layouts[i].zones || [];
        for (let j=0;j<zones.length;++j) {
            const z=zones[j];
            if (z.length===4 && z[0]===0 && z[1]===0 && z[2]===1 && z[3]===1)
                return {layout:i,zone:j};
        }
    }
    return null;
}
function drop(layouts,width,x,y,active) {
    if (!active || !Number.isFinite(width) || width<=0 || !Number.isFinite(x)
        || !Number.isFinite(y) || x<0 || x>=width || y<0) return null;
    const selected=hit(layouts,width,x,y);
    if (selected) return selected;
    // Only the top strip maximises implicitly. Passing through it and then
    // dropping elsewhere must still let the user abandon the Snap gesture.
    return y<=24 ? complete(layouts) : null;
}
function sameDrag(a,b) {
    return !!a && !!b && a.address===b.address && a.expectedPid===b.expectedPid
        && a.stableId===b.stableId && a.monitor===b.monitor;
}
function area(m) {
    if (!m) return {x:0,y:0,width:1,height:1};
    let w=m.width/m.scale, h=m.height/m.scale;
    if (m.transform%2) {const value=w;w=h;h=value;}
    const r=m.reserved || [0,0,0,0];
    return {x:r[0]+9,y:r[1]+9,width:w-r[0]-r[2]-18,height:h-r[1]-r[3]-18};
}
