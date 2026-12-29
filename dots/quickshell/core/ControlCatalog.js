.pragma library
function base(english) {
    const rows=[
      ["account","Tu cuenta","Your account","account_circle","Sesión","triple"],
      ["network","Wi-Fi","Wi-Fi","wifi","Conectividad","pill"],
      ["bluetooth","Bluetooth","Bluetooth","bluetooth","Conectividad","circle"],
      ["vpn","VPN","VPN","shield","Conectividad","circle"],
      ["theme","Colores","Colours","palette","Pantalla","pill"],
      ["colour-mode","Modo oscuro","Dark mode","contrast","Pantalla","circle"],
      ["wallpaper","Fondo de pantalla","Wallpaper","wallpaper","Pantalla","circle"],
      ["language","Idioma","Language","translate","Sistema","circle"],
      ["presentation","Modo presentación","Presentation mode","present_to_all","Pantalla","pill"],
      ["notifications","No molestar","Do Not Disturb","notifications","Sistema","circle"],
      ["microphone","Micrófono","Microphone","mic","Audio","circle"],
      ["volume","Volumen","Volume","volume_up","Audio","wide"],
      ["brightness","Brillo","Brightness","brightness_6","Pantalla","wide"],
      ["media","Reproducción","Now playing","play_arrow","Audio","square"],
      ["sunset","Luz nocturna","Night light","nightlight","Pantalla","circle"],
      ["system","Resumen del sistema","System overview","monitoring","Sistema","circle"],
      ["battery","Batería","Battery","battery_full","Sistema","pill"],
      ["ram","RAM","RAM","memory","Sistema","circle"],
      ["cpu","CPU","CPU","speed","Sistema","circle"],
      ["disk","Disco","Disk","storage","Sistema","circle"],
      ["network-speed","Velocidad de red","Network speed","swap_vert","Conectividad","pill"],
      ["clock","Fecha y calendario","Date and calendar","calendar_month","Sistema","pill"],
      ["updates","Actualizaciones","Updates","deployed_code_update","Sistema","circle"],
      ["lock","Bloquear","Lock","lock","Sesión","circle"],
      ["power","Energía","Power","power_settings_new","Sesión","circle"],
      ["launcher","Aplicaciones","Apps","apps","Aplicaciones","circle"],
      ["windows","Ventanas","Windows","grid_view","Sistema","circle"],
      ["stage","Tira de espacios","Workspace strip","thumbnail_bar","Pantalla","circle"],
      ["settings","Ajustes rápidos","Quick settings","tune","Sistema","circle"],
      ["screenshot","Captura de pantalla","Screenshot","screenshot_region","Sistema","circle"],
      ["record","Grabar pantalla","Screen recording","screen_record","Sistema","circle"],
      ["clipboard","Portapapeles","Clipboard","content_paste","Sistema","circle"],
      ["search","Búsqueda universal","Universal search","search","Sistema","circle"]];
    const categories={"Conectividad":"Connectivity","Pantalla":"Display","Sistema":"System","Audio":"Audio","Sesión":"Session","Aplicaciones":"Applications"};
    return rows.map(r=>({id:r[0],name:english?r[2]:r[1],icon:r[3],category:english?categories[r[4]]:r[4],shape:r[5],kind:"system"}));
}
