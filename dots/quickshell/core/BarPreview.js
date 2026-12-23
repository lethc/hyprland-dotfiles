.pragma library

function leftItems(english,workspace,application,menu) {
    const labels=english?["Applications","Workspaces","Open applications","Application menu"]:["Aplicaciones","Espacios","Aplicaciones abiertas","Menú de la aplicación"];
    const ids=["arch","workspaces","applications","menu"];
    const icons=["apps","","","menu"];
    const texts=["",workspace || "I · II",application || "Apps",menu || ""];
    return ids.map((id,index)=>({key:"left:"+id,id:"",name:labels[index],icon:icons[index],label:texts[index]}));
}

// How a control of the bar looks now, as plain data for its preview in Settings
// (modules/bar/BarPreviewPiece.qml). Null: there is no such control, or it draws itself.
function look(control) {
    if (!control)
        return null;
    if (control.metricKey !== undefined && control.symbol !== undefined)
        return {kind: "metric", metricKey: control.metricKey, title: control.title, label: control.label, symbol: control.symbol, value: isFinite(control.value) ? control.value : 0};
    if (control.icon === undefined || control.written !== undefined)
        return null;
    return {
        kind: "cell", icon: control.icon, label: control.label, level: control.level, active: control.active, emphasized: control.emphasized,
        ink: String(control.ink), tone: String(control.tone), fill: String(control.fill), outline: String(control.outline), padding: control.padding
    };
}
