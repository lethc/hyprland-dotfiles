.pragma library

function leftItems(english,workspace,application,menu) {
    const labels=english?["Applications","Workspaces","Open applications","Application menu"]:["Aplicaciones","Espacios","Aplicaciones abiertas","Menú de la aplicación"];
    const ids=["arch","workspaces","applications","menu"];
    const icons=["apps","","","menu"];
    const texts=["",workspace || "I · II",application || "Apps",menu || ""];
    return ids.map((id,index)=>({key:"left:"+id,id:"",name:labels[index],icon:icons[index],label:texts[index]}));
}
