.pragma library

// Every section and subpage of the Settings window. Paths are "section" or
// "section/page"; `words` only feed the sidebar search. A page with `parent`
// is opened from that page (not listed in its section) and goes back to it.
var sections = [
    {id: "system", icon: "computer", title: ["Sistema", "System"], pages: [
        {id: "account", icon: "account_circle", title: ["Tu cuenta", "Your account"], detail: ["Foto de perfil", "Profile picture"], words: "cuenta account usuario user perfil profile foto photo imagen picture avatar bloqueo lock"},
        {id: "display", icon: "monitor", title: ["Pantalla", "Display"], detail: ["Resolución, frecuencia, escala y luz nocturna", "Resolution, refresh rate, scaling and night light"], words: "monitor resolucion resolution hz refresco escala scale rotacion rotation brillo night sunset"},
        {id: "profiles", icon: "monitor_weight", title: ["Perfiles de escritorio", "Desktop profiles"], detail: ["Distribución de pantallas y espacios de trabajo", "Display and workspace arrangements"], words: "monitor hdmi pantallas workspaces salida portátil laptop docked perfil profiles"},
        {id: "language", icon: "translate", title: ["Idioma", "Language"], detail: ["Idioma de la interfaz y de la terminal", "Interface and terminal language"], words: "idioma language español english terminal region"},
        {id: "datetime", icon: "schedule", title: ["Fecha y hora", "Date and time"], detail: ["Formato del reloj de la barra", "Format of the bar clock"], words: "reloj clock fecha date hora time 24 am pm segundos seconds"},
        {id: "about", icon: "info", title: ["Acerca de este equipo", "About this computer"], detail: ["Sistema, procesador, memoria, versiones y zona horaria", "System, processor, memory, versions and time zone"], words: "about acerca kernel cpu ram memoria version hyprland quickshell zona horaria timezone"}
    ]},
    {id: "personalization", icon: "palette", title: ["Personalización", "Personalisation"], pages: [
        {id: "theme", icon: "dashboard", title: ["Tema del escritorio", "Desktop theme"], detail: ["Skyline, Groundwork, Deepin, Kali o i3, con sus iconos", "Skyline, Groundwork, Deepin, Kali or i3, with their icons"], words: "estilo style deepin kali tema theme escritorio skyline groundwork iconos icons nirvana sevi carpetas folders acento accent"},
        {id: "colors", icon: "contrast", title: ["Colores", "Colours"], detail: ["Paleta clara u oscura y cambio automático", "Light or dark palette and automatic switching"], words: "colores colors colours paleta palette claro oscuro light dark automatico"},
        {id: "i3bar", parent: "theme", icon: "terminal", title: ["Barra i3", "i3 bar"], detail: ["Módulos de estado y privacidad para directos", "Status modules and privacy for streams"], words: "i3 i3bar i3status barra bar modulos modules privacidad privacy directo stream livestream ip ipv6 wifi red network ocultar hide"},
        {id: "bar", icon: "toolbar", title: ["Barra superior", "Top bar"], detail: ["Tema, fondo, indicadores y orden", "Theme, background, indicators and order"], words: "barra bar tema theme vidrio glass islas islands mezcla mix fondo background logo espacios workspaces actualizaciones updates material"},
        {id: "locations", parent: "bar", icon: "rule", title: ["Dónde está cada control", "Where each control is"], detail: ["En la barra, en Ajustes rápidos, en ambos u oculto", "In the bar, in Quick Settings, in both or hidden"], words: "controles controls ubicacion location barra bar panel ocultar hide"},
        {id: "controls", icon: "tune", title: ["Controles", "Controls"], detail: ["Qué hay en la barra y en Ajustes rápidos", "What appears in the bar and Quick Settings"], words: "controles controls quick ajustes rapidos panel ordenar"},
        {id: "desktop", icon: "desktop_windows", title: ["Escritorio", "Desktop"], detail: ["Iconos y widgets sobre el fondo de pantalla", "Icons and widgets over the wallpaper"], words: "escritorio desktop iconos icons widget ticktick hoy today tareas tasks habitos habits ahora now semana week progreso progress enfoque focus pomodoro ingles english vocabulario cuentas regresivas countdowns tamaño size fondo wallpaper ordenar agrupar organizar colecciones group collections widgets monitor monitores monitors pantalla pantallas screen todos all"},
        {id: "countdowns", parent: "desktop", icon: "hourglass_top", title: ["Cuentas regresivas", "Countdowns"], detail: ["Estilo del widget y qué cuentas se ven", "Widget style and which countdowns are shown"], words: "cuentas regresivas cuenta atras countdown countdowns ticktick widget escritorio desktop dias days estilo style lista tarjeta mosaico anillos linea tiempo numero"},
        {id: "focus", parent: "desktop", icon: "timer", title: ["Enfoque", "Focus"], detail: ["Duración de las sesiones y los descansos", "Length of the sessions and rests"], words: "enfoque focus pomodoro temporizador timer sesion session descanso rest minutos minutes ticktick widget escritorio desktop concentracion"},
        {id: "english", parent: "desktop", icon: "translate", title: ["Vocabulario", "Vocabulary"], detail: ["Estilo del widget, qué palabras salen y cada cuánto cambian", "Widget style, which words appear and how often they change"], words: "ingles english idiomas languages español spanish vocabulario vocabulary palabras words phrasal verbs pronunciacion fonetica repaso tarjeta estilo style apuntes notas obsidian markdown widget escritorio desktop"},
        {id: "wallpaper", icon: "wallpaper", title: ["Fondos de pantalla", "Wallpapers"], detail: ["Carpeta de la que elige el selector de fondos", "Folder the wallpaper picker chooses from"], words: "fondo fondos wallpaper wallpapers carpeta folder directorio directory imagenes images selector picker claro oscuro light dark aleatorio random"},
        {id: "dock", icon: "space_dashboard", title: ["Dock", "Dock"], detail: ["Posición, tamaño y ocultación automática", "Position, size and auto-hide"], words: "dock iconos posicion position ocultar hide ampliacion magnification"}
    ]},
    {id: "windows", icon: "select_window", title: ["Ventanas", "Windows"], pages: [
        {id: "effects", icon: "auto_awesome", title: ["Efectos", "Effects"], detail: ["Esquinas, bordes, desenfoque, sombras y animaciones", "Corners, borders, blur, shadows and animations"], words: "esquinas rounding borde border blur desenfoque sombra shadow opacidad opacity animaciones animations dim gaps espacio titulo title barra bar botones buttons hyprbars glossy relieve sombra shadow simbolo iconos hover cursor"},
        {id: "layout", icon: "view_quilt", title: ["Distribución", "Layout"], detail: ["Layout por defecto de los workspaces, columnas y ventanas flotantes", "Default workspace layout, columns and floating windows"], words: "layout distribucion dwindle master scrolling monocle flotante cascada junto al widget widgets cuentas regresivas countdowns beside predeterminado defecto default workspace columnas snap imantar foco focus esquinas corners redondeadas rounded rectas cuadradas square pantalla completa full screen maximizada maximized sin margenes edge-to-edge libre free"},
        {id: "strip", icon: "thumbnail_bar", title: ["Tira de espacios", "Workspace strip"], detail: ["Miniaturas de los otros espacios al lado de la pantalla", "Thumbnails of the other workspaces at the side of the screen"], words: "tira strip espacios workspaces miniaturas thumbnails previsualizacion preview lateral side borde edge monitor fija fixed ocultar hide arrastrar drag organizador organizer"}
    ]},
    {id: "devices", icon: "keyboard", title: ["Dispositivos", "Devices"], pages: [
        {id: "keyboard", icon: "keyboard", title: ["Teclado", "Keyboard"], detail: ["Distribución y repetición de teclas", "Layout and key repeat"], words: "teclado keyboard distribucion layout repeticion repeat numlock"},
        {id: "mouse", icon: "mouse", title: ["Ratón y panel táctil", "Mouse and touchpad"], detail: ["Velocidad, desplazamiento y clic", "Speed, scrolling and clicking"], words: "raton mouse touchpad panel tactil velocidad speed scroll desplazamiento natural zurdo left cursor foco"},
        {id: "gestures", icon: "gesture", title: ["Gestos del trackpad", "Trackpad gestures"], detail: ["Dirección, sensibilidad y acciones", "Direction, sensitivity and actions"], words: "gestos gestures trackpad touchpad tres cuatro dedos swipe pellizco pinch invertir workspaces"}
    ]},
    {id: "search", icon: "search", title: ["Buscador", "Search"], pages: [
        {id: "sources", icon: "manage_search", title: ["Buscador universal", "Universal search"], detail: ["Fuentes de resultados y motor web", "Result sources and web engine"], words: "buscador search launcher fuentes sources web google motor engine archivos files apps"}
    ]}
];

// Pairs that went through a QML model arrive as sequences, not JS arrays.
function text(pair, english) {
    if (pair === undefined || pair === null)
        return "";
    if (typeof pair === "string")
        return pair;
    return String(pair[english ? 1 : 0] ?? pair[0] ?? "");
}

function section(id) {
    return sections.find(s => s.id === id) || sections[0];
}

function page(path) {
    const parts = String(path || "").split("/");
    const s = section(parts[0]);
    return parts.length > 1 ? s.pages.find(p => p.id === parts[1]) || null : null;
}

// "bar" -> "personalization/bar"; unknown paths fall back to a section.
function normalize(path) {
    const parts = String(path || "").split("/");
    if (parts.length > 1) {
        const s = sections.find(item => item.id === parts[0]);
        if (s && s.pages.some(p => p.id === parts[1]))
            return s.id + "/" + parts[1];
        if (s)
            return s.id;
    }
    const s = sections.find(item => item.id === parts[0]);
    if (s)
        return s.pages.length === 1 ? s.id + "/" + s.pages[0].id : s.id;
    for (const item of sections)
        if (item.pages.some(p => p.id === parts[0]))
            return item.id + "/" + parts[0];
    return "personalization";
}

function search(query, english) {
    const words = String(query || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").trim().split(/\s+/).filter(Boolean);
    if (!words.length)
        return [];
    const plain = value => value.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
    const results = [];
    for (const s of sections)
        for (const p of s.pages) {
            const haystack = plain([p.title[0], p.title[1], p.detail[0], p.detail[1], s.title[0], s.title[1], p.words].join(" "));
            if (words.every(word => haystack.includes(word)))
                results.push({path: s.id + "/" + p.id, icon: p.icon, title: text(p.title, english), detail: text(s.title, english) + " · " + text(p.detail, english)});
        }
    return results;
}
