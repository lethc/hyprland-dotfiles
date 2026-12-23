.pragma library

function leftItems(english,workspace,application,menu) {
    const labels=english?["Applications","Workspaces","Tasks","Notes","Other special workspaces","Workspace layout","Open applications","Application menu"]:["Aplicaciones","Espacios","Tareas","Notas","Otros espacios especiales","Layout del espacio","Aplicaciones abiertas","Menú de la aplicación"];
    const ids=["arch","workspaces","todos","notes","extra-specials","layout","applications","menu"];
    const icons=["apps","","checklist","sticky_note_2","layers","view_quilt","","menu"];
    const texts=["",workspace || "I · II","","","","",application || "Apps",menu || ""];
    return ids.map((id,index)=>({key:"left:"+id,id:"",name:labels[index],icon:icons[index],label:texts[index]}));
}
