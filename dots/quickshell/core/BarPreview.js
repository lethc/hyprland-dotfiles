.pragma library

function leftItems(english,workspace,application,menu,layout) {
    const labels=english?["Applications","Workspaces","Workspace name","Tasks","Notes","Other special workspaces","Workspace layout","Separator","Open applications","Application menu"]:["Aplicaciones","Espacios","Nombre del espacio","Tareas","Notas","Otros espacios especiales","Layout del espacio","Separador","Aplicaciones abiertas","Menú de la aplicación"];
    const ids=["arch","workspaces","workspace-name","todos","notes","extra-specials","layout","separator","applications","menu"];
    const icons=["apps","","","checklist","sticky_note_2","layers","view_quilt","","","menu"];
    const texts=["","••━••",workspace || (english?"Workspace":"Espacio"),"","","",layout || "","|",application || "Apps",menu || ""];
    return ids.map((id,index)=>({key:"left:"+id,id:"",name:labels[index],icon:icons[index],label:texts[index]}));
}
