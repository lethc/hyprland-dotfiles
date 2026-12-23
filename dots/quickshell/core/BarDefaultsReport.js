.pragma library
.import "ClockFormat.js" as ClockFormat
.import "ControlLayout.js" as ControlLayout
.import "ControlCatalog.js" as ControlCatalog
.import "BarDefaults.js" as BarDefaults

// Compares every top bar preference with the value a fresh installation uses.
// Clock, control and order defaults come from the code that applies them,
// evaluated with an empty snapshot. appearance() mirrors AppearanceSettings;
// keep both in sync when a preference or its default changes.
//
// report(state, english, engines) -> [{id, title, rows: [{id, label,
//     defaultValue, currentValue, changed, edit}], reset}]
// edit says how Settings changes the row: {target, key, type, value,
//     defaultRaw, options}. type is "choice" (options: [{value, label}]),
//     "toggle" (booleans) or "reset" (only restoring the default).
// reset: only in the order group, the edit that restores every order; null with nothing to restore.
// state: {appearance, controls, layout, blocked, skyline}: the AppearanceSettings, ControlCenter
//        and BarLayout snapshots; blocked maps an appearance key to the values that cannot be
//        chosen now ({barMaterial: ["none"]}), shown disabled (the bar's "gradient" or "none"). engines: [{value, label}] for
//        web search. skyline: the Skyline style is in use; it only names a workspace when its
//        number is shown, so the look of the name is left out while it is not.

function tr(english, es, en) { return english ? en : es; }

function choice(english, labels, value) {
    const pair = labels[value];
    return pair ? tr(english, pair[0], pair[1]) : String(value);
}

function yesNo(english, value) { return value ? tr(english, "Sí", "Yes") : tr(english, "No", "No"); }

function row(id, label, defaultValue, currentValue, edit) {
    return {id: id, label: label, defaultValue: defaultValue, currentValue: currentValue, changed: defaultValue !== currentValue, edit: edit || null};
}

// blocked: values that cannot be chosen right now; their labels say so.
function options(english, labels, blocked) {
    return Object.keys(labels).map(value => {
        const refused = (blocked || []).includes(value);
        const label = choice(english, labels, value);
        return {value: value, label: refused ? label + tr(english, " · no disponible con este fondo de pantalla", " · unavailable on this wallpaper") : label, blocked: refused};
    });
}

function choiceEdit(target, key, english, labels, defaultRaw, value, blocked) {
    return {target: target, key: key, type: "choice", value: value, defaultRaw: defaultRaw, options: options(english, labels, blocked)};
}

function toggleEdit(target, key, defaultRaw, value) {
    return {target: target, key: key, type: "toggle", value: value, defaultRaw: defaultRaw, options: []};
}

function resetEdit(target, key) {
    return {target: target, key: key, type: "reset", value: null, defaultRaw: null, options: []};
}

// The same normalisation AppearanceSettings applies to its snapshot.
function appearance(snapshot) {
    const s = snapshot || {};
    return {
        barMaterial: ["none", "clear"].includes(s.barMaterial) ? "none" : ["glass", "standard", "transparent"].includes(s.barMaterial) ? "glass" : "gradient",
        barTheme: ["islands", "mix"].includes(s.barTheme) ? s.barTheme : "glass",
        archLogoMode: s.archLogoMode === "original" ? "original" : "theme",
        workspaceNameMode: s.workspaceNameMode === "accent" ? "accent" : "neutral",
        workspaceNameShown: s.workspaceNameShown === true,
        workspaceNameBold: s.workspaceNameBold !== false,
        workspaceNameItalic: s.workspaceNameItalic === true,
        workspaceNameOutline: s.workspaceNameOutline === true,
        systemStatsMode: ["grouped", "rings"].includes(s.systemStatsMode) ? s.systemStatsMode : "compact",
        updatesCountMode: s.updatesCountMode === "sources" ? "sources" : "total",
        webSearchEngine: typeof s.webSearchEngine === "string" ? s.webSearchEngine : "g"
    };
}

var materials = {glass: ["Cristal", "Glass"], gradient: ["Degradado", "Gradient"], none: ["Sin efecto", "No effect"]};
var barThemes = {glass: ["Clásica", "Classic"], islands: ["Islas", "Islands"], mix: ["Mezcla", "Mix"]};
var logoModes = {theme: ["Seguir los colores", "Follow the colours"], original: ["Azul original de Arch", "Original Arch blue"]};
var nameModes = {neutral: ["Neutro (blanco/negro)", "Neutral (white/black)"], accent: ["Color de acento", "Accent colour"]};
var statsModes = {compact: ["Nombre y porcentaje", "Name and percentage"], rings: ["Anillos e iconos", "Rings and icons"], grouped: ["Barra compacta", "Compact bar"]};
var updateModes = {total: ["Un solo contador (total)", "One counter (total)"], sources: ["Separar Arch y AUR", "Separate Arch and AUR"]};
var weekdayStyles = {long: ["Nombre del día completo", "Full weekday name"], short: ["Día abreviado", "Abbreviated weekday"]};
var dateFormats = {text: ["Día y mes en texto", "Day and month as text"], dmy: ["Día / mes", "Day / month"], mdy: ["Mes / día", "Month / day"]};
var clockOrders = {"date-time": ["Después de la fecha", "After the date"], "time-date": ["Antes de la fecha", "Before the date"]};
var locations = {both: ["Barra y panel", "Bar and panel"], bar: ["Solo en la barra", "Bar only"], panel: ["Solo en el panel", "Panel only"], gallery: ["Oculto (galería)", "Hidden (gallery)"]};

function engineLabel(engines, id) {
    const engine = (engines || []).find(item => item.value === id);
    return engine ? engine.label : id;
}

function appearanceGroups(snapshot, english, engines, blocked, skyline) {
    const d = appearance({}), c = appearance(snapshot);
    const pick = (labels, key) => row(key, "", choice(english, labels, d[key]), choice(english, labels, c[key]), choiceEdit("appearance", key, english, labels, d[key], c[key], (blocked || {})[key]));
    const flag = (key, label) => row(key, label, yesNo(english, d[key]), yesNo(english, c[key]), toggleEdit("appearance", key, d[key], c[key]));
    const engineLabels = {};
    (engines || []).forEach(engine => engineLabels[engine.value] = [engine.label, engine.label]);
    if (!engineLabels[c.webSearchEngine]) engineLabels[c.webSearchEngine] = [c.webSearchEngine, c.webSearchEngine];
    const named = (r, label) => Object.assign(r, {label: label});
    return [
        {id: "bar", title: tr(english, "Apariencia de la barra", "Bar appearance"), rows: [
            named(pick(barThemes, "barTheme"), tr(english, "Tema", "Theme")),
            named(pick(materials, "barMaterial"), tr(english, "Fondo", "Background"))]},
        {id: "arch", title: tr(english, "Logo de Arch", "Arch logo"), rows: [
            named(pick(logoModes, "archLogoMode"), tr(english, "Color", "Colour"))]},
        {id: "workspace-name", title: tr(english, "Nombre del espacio", "Workspace name"), rows: [
            flag("workspaceNameShown", tr(english, "Mostrar el número en Skyline", "Show the number in Skyline")),
            named(pick(nameModes, "workspaceNameMode"), tr(english, "Color", "Colour")),
            flag("workspaceNameBold", tr(english, "Negrita", "Bold")),
            flag("workspaceNameItalic", tr(english, "Cursiva", "Italic")),
            flag("workspaceNameOutline", tr(english, "Contorno de las letras", "Letter outline"))]
            .filter(item => item.id === "workspaceNameShown" || !skyline || c.workspaceNameShown)},
        {id: "stats", title: tr(english, "Indicadores del sistema", "System indicators"), rows: [
            named(pick(statsModes, "systemStatsMode"), tr(english, "Estilo", "Style"))]},
        {id: "updates", title: tr(english, "Actualizaciones", "Updates"), rows: [
            named(pick(updateModes, "updatesCountMode"), tr(english, "Contador", "Counter"))]},
        {id: "search", title: tr(english, "Búsqueda web", "Web search"), rows: [
            row("webSearchEngine", tr(english, "Buscador predeterminado", "Default search engine"), engineLabel(engines, d.webSearchEngine), engineLabel(engines, c.webSearchEngine),
                choiceEdit("appearance", "webSearchEngine", english, engineLabels, d.webSearchEngine, c.webSearchEngine))]}
    ];
}

function clockGroup(snapshot, english) {
    const d = ClockFormat.settings({}), c = ClockFormat.settings(snapshot);
    const flag = (key, es, en) => row(key, tr(english, es, en), yesNo(english, d[key]), yesNo(english, c[key]), toggleEdit("clock", key, d[key], c[key]));
    const pick = (key, labels, es, en) => row(key, tr(english, es, en), choice(english, labels, d[key]), choice(english, labels, c[key]), choiceEdit("clock", key, english, labels, d[key], c[key]));
    return {id: "clock", title: tr(english, "Fecha y hora", "Date and time"), rows: [
        flag("clockShowWeekday", "Día de la semana", "Day of the week"),
        flag("clockShowDate", "Día y mes", "Day and month"),
        flag("clockShowYear", "Año", "Year"),
        flag("clockShowTime", "Hora", "Time"),
        flag("clockShowSeconds", "Segundos", "Seconds"),
        flag("clock24Hour", "Hora de 24 horas", "24-hour time"),
        flag("clockShowPeriod", "Mostrar a. m. / p. m.", "Show AM / PM"),
        pick("clockWeekdayStyle", weekdayStyles, "Nombre del día", "Weekday name"),
        pick("clockDateFormat", dateFormats, "Formato de la fecha", "Date format"),
        pick("clockOrder", clockOrders, "Posición de la hora", "Time position")]};
}

function controlName(english, id, remembered) {
    const meta = ControlCatalog.base(english).find(item => item.id === id) || (remembered || {})[id];
    return meta ? meta.name : id;
}

// A control belongs in this report when the bar shows it by default or now.
function controlsGroup(snapshot, english) {
    const s = snapshot || {};
    const inBar = location => location === "bar" || location === "both";
    const ids = ControlCatalog.base(english).map(item => item.id).concat(Object.keys(s.controls || {}));
    const rows = [];
    ids.filter((id, index) => ids.indexOf(id) === index).forEach(id => {
        const fallback = ControlLayout.location({}, id), current = ControlLayout.location(s, id);
        if (!inBar(fallback) && !inBar(current))
            return;
        rows.push(row("control:" + id, controlName(english, id, s.remembered), choice(english, locations, fallback), choice(english, locations, current),
            choiceEdit("control", id, english, locations, fallback, current)));
    });
    const outputs = Object.keys(s.monitorBars || {});
    if (outputs.length)
        rows.push(row("control:monitors", tr(english, "Controles por monitor", "Per-monitor controls"), tr(english, "Iguales en todos", "Same on all"), tr(english, "Propios en ", "Custom on ") + outputs.join(", "), Object.assign(resetEdit("monitorBars", "monitorBars"), {outputs: outputs})));
    return {id: "controls", title: tr(english, "Controles en la barra", "Bar controls"), rows: rows};
}

// Only the relative order of keys both lists contain matters: tray icons and
// optional controls come and go without changing the user's arrangement.
function sameOrder(saved, defaults) {
    const common = (saved || []).filter(key => defaults.includes(key));
    const expected = defaults.filter(key => common.includes(key));
    return common.every((key, index) => key === expected[index]);
}

function orderGroup(snapshot, english) {
    const s = snapshot || {};
    const standard = tr(english, "Predeterminado", "Default"), custom = tr(english, "Personalizado", "Custom");
    const outputs = Object.keys(s.monitorOrders || {});
    const rows = [
        row("order:left", tr(english, "Lado izquierdo", "Left side"), standard, sameOrder(s.leftOrder, BarDefaults.left) ? standard : custom, resetEdit("order", "leftOrder")),
        row("order:right", tr(english, "Lado derecho", "Right side"), standard, sameOrder(s.order, BarDefaults.status) ? standard : custom, resetEdit("order", "order"))
    ];
    if (outputs.length)
        rows.push(row("order:monitors", tr(english, "Orden por monitor", "Per-monitor order"), tr(english, "Igual en todos", "Same on all"), tr(english, "Propio en ", "Custom on ") + outputs.join(", "), Object.assign(resetEdit("monitorOrders", "monitorOrders"), {outputs: outputs})));
    if ((s.i3Order || []).length)
        rows.push(row("order:i3", tr(english, "Barra i3", "i3 bar"), standard, custom, resetEdit("order", "i3Order")));
    return {id: "order", title: tr(english, "Orden de los elementos", "Item order"), rows: rows,
        reset: rows.some(item => item.changed) ? Object.assign(resetEdit("orders", "orders"), {outputs: outputs}) : null};
}

function report(state, english, engines) {
    const s = state || {};
    return appearanceGroups(s.appearance, english, engines, s.blocked, s.skyline)
        .concat([clockGroup(s.appearance, english), controlsGroup(s.controls, english), orderGroup(s.layout, english)]);
}

function changedCount(groups) {
    return groups.reduce((total, group) => total + group.rows.filter(item => item.changed).length, 0);
}
