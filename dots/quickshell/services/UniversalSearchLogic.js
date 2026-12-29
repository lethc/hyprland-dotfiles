.pragma library
function modes(english) {
    return [
        {id: "all", label: english ? "All" : "Todo", icon: "search", key: "0"},
        {id: "apps", label: english ? "Apps" : "Apps", icon: "apps", key: "1"},
        {id: "files", label: english ? "Files" : "Archivos", icon: "folder_open", key: "2"},
        {id: "actions", label: english ? "Actions" : "Acciones", icon: "bolt", key: "3"},
        {id: "clipboard", label: english ? "Clipboard" : "Portapapeles", icon: "content_paste", key: "4"},
        {id: "pinned", label: english ? "Pinned" : "Fijados", icon: "keep", key: ""},
        {id: "web", label: "Web", icon: "language", key: ""},
        {id: "translate", label: english ? "Translate" : "Traducir", icon: "translate", key: ""},
        {id: "dictionary", label: english ? "Dictionary" : "Diccionario", icon: "dictionary", key: ""},
        {id: "emoji", label: "Emoji", icon: "mood", key: ""},
        {id: "layout", label: "Layout", icon: "dashboard", key: ""},
        {id: "style", label: english ? "Desktop" : "Escritorio", icon: "desktop_windows", key: ""},
        {id: "colors", label: english ? "Colours" : "Colores", icon: "palette", key: ""},
        {id: "herdr", label: "Herdr", icon: "terminal", key: ""},
        {id: "bookmarks", label: english ? "Bookmarks" : "Marcadores", icon: "bookmarks", key: ""},
        {id: "wallpaper", label: english ? "Wallpapers" : "Fondos", icon: "wallpaper", key: ""},
        {id: "config", label: english ? "Configs" : "Configuraciones", icon: "settings", key: ""},
        {id: "places", label: english ? "Folders" : "Carpetas", icon: "folder", key: ""}
    ];
}
function modePrefix(query) {
    const match = /^@(apps|files|actions|clipboard|pinned|web|herdr|bookmarks|wallpaper|config|places|translate|tr|layout|style|colors|emoji|dictionary|dict|dic)\s([\s\S]*)$/.exec(query);
    return match ? {mode: match[1] === "tr" ? "translate" : match[1].startsWith("dic") ? "dictionary" : match[1], query: match[2]} : null;
}
// Words that open a mode from All when followed by a space ("tema " → Desktop styles).
function keywordMode(query) {
    const match = /^(?:(tema|temas|theme|themes)|(colou?rs?|colores)|(emojis?))\s([\s\S]*)$/i.exec(query);
    return match ? {mode: match[1] ? "style" : match[2] ? "colors" : "emoji", query: match[4]} : null;
}
function category(source, english) {
    const labels = {window: ["Ventanas", "Windows"], app: ["Aplicaciones", "Applications"], file: ["Archivos", "Files"], bookmark: ["Marcadores", "Bookmarks"], config: ["Configuraciones", "Configurations"], herdr: ["Sesiones Herdr", "Herdr sessions"], clipboard: ["Portapapeles", "Clipboard"], action: ["Acciones", "Actions"], menu: ["Menú de la aplicación", "Application menu"], wallpaper: ["Fondos", "Wallpapers"], web: ["Web", "Web"], engine: ["Buscadores", "Search engines"], layout: ["Layout del workspace", "Workspace layout"], style: ["Estilo del escritorio", "Desktop style"], palette: ["Colores", "Colours"], emoji: ["Emoji", "Emoji"]};
    return (labels[source] || [source, source])[english ? 1 : 0];
}
function flattenMenus(items, english, prefix) {
    let result = [];
    for (const item of items || []) {
        if (item.separator || item.visible === false || item.enabled === false) continue;
        const path = (prefix ? prefix + " › " : "") + item.label;
        if (item.children?.length) result = result.concat(flattenMenus(item.children, english, path));
        else if (!item.submenu) result.push({source: "menu", id: item.id, title: item.label, subtitle: path, icon: "menu_open", shortcut: item.shortcut || ""});
    }
    return result;
}
function filter(items, query) {
    const words = query.toLocaleLowerCase().trim().split(/\s+/).filter(Boolean);
    return items.filter(item => words.every(word => (item.title + " " + (item.subtitle || "")).toLocaleLowerCase().includes(word)));
}
function size(bytes) {
    if (bytes === undefined) return "";
    if (bytes < 1024) return bytes + " B";
    const units = ["KB", "MB", "GB", "TB"];
    let value = bytes / 1024, i = 0;
    while (value >= 1024 && i < units.length - 1) { value /= 1024; i++; }
    return value.toFixed(value >= 10 ? 0 : 1) + " " + units[i];
}

// The translator's language picker: languages whose name (in either UI
// language) or code contains what was typed, ignoring case and accents.
// Names that start with it come first.
function foldText(text) {
    return String(text || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}
function filterLanguages(languages, names, text) {
    const needle = foldText(text).trim();
    if (!needle)
        return languages.slice();
    const starts = [], contains = [];
    languages.forEach(language => {
        const words = [language.label, language.value].concat(names?.[language.value] || []).map(foldText);
        if (words.some(w => w.startsWith(needle) || w.split(/[\s(]+/).some(part => part.startsWith(needle))))
            starts.push(language);
        else if (words.some(w => w.includes(needle)))
            contains.push(language);
    });
    return starts.concat(contains);
}
