.pragma library

function leftItems(english,workspace,application,menu,layout) {
    const labels=english?["Applications","Workspaces","Workspace name","Tasks","Notes","Workspace layout","Separator","Open applications","Application menu"]:["Aplicaciones","Espacios","Nombre del espacio","Tareas","Notas","Layout del espacio","Separador","Aplicaciones abiertas","Menú de la aplicación"];
    const ids=["arch","workspaces","workspace-name","todos","notes","layout","separator","applications","menu"];
    const icons=["apps","","","checklist","sticky_note_2","view_quilt","","","menu"];
    const texts=["","••━••",workspace || (english?"Workspace":"Espacio"),"","",layout || "","|",application || "Apps",menu || ""];
    return ids.map((id,index)=>({key:"left:"+id,id:"",name:labels[index],icon:icons[index],label:texts[index]}));
}
