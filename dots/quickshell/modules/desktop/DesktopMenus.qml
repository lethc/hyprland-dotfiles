pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services/Countdowns.js" as Countdowns
import "../../services/DesktopWidgets.js" as Widgets
import "../../services/English.js" as English

// Menu rows for the desktop, its files and collections.
QtObject {
    id: menus

    required property var store
    required property var surface

    readonly property var sortRows: [
        {id: "name", text: Language.tr("Nombre", "Name")},
        {id: "mtime", text: Language.tr("Fecha de modificación", "Time modified")},
        {id: "ctime", text: Language.tr("Fecha de creación", "Time created")},
        {id: "size", text: Language.tr("Tamaño", "Size")},
        {id: "type", text: Language.tr("Tipo", "Type")}
    ]

    function sortMenu() {
        return sortRows.map(row => ({
            text: row.text,
            checked: store.sort === row.id,
            run: () => store.setSort(row.id)
        }));
    }
    function separator() { return {separator: true}; }

    function desktopRows(cell) {
        const templates = [{text: Language.tr("Documento de texto", "Text document"), icon: "description", run: () => store.newFile("", cell)}];
        if (store.templates.length)
            templates.push(separator());
        for (const template of store.templates)
            templates.push({text: template.label, icon: "draft", run: () => store.newFile(template.path, cell)});
        const rows = [
            {text: Language.tr("Nueva carpeta", "New folder"), icon: "create_new_folder", shortcut: "Ctrl+Mayús+N", run: () => store.newFolder(cell)},
            {text: Language.tr("Nuevo documento", "New document"), icon: "note_add", children: templates},
            separator(),
            {text: Language.tr("Seleccionar todo", "Select all"), icon: "select_all", shortcut: "Ctrl+A", enabled: surface.visibleItems.length > 0, run: () => surface.selectAll()},
            {text: Language.tr("Pegar", "Paste"), icon: "content_paste", shortcut: "Ctrl+V", enabled: store.clipboardHasFiles || store.clipboardHasImage, run: () => store.paste(cell)},
            {text: Language.tr("Actualizar", "Refresh"), icon: "refresh", shortcut: "F5", run: () => store.refresh()},
            separator()
        ];
        if (!store.organized)
            rows.push({text: Language.tr("Agrupar por tipo", "Group by type"), icon: "dashboard_customize", run: () => store.organize()});
        if (store.organized) {
            rows.push({text: store.collectionsHidden ? Language.tr("Mostrar colecciones", "Show collections") : Language.tr("Ocultar colecciones", "Hide collections"),
                       icon: store.collectionsHidden ? "visibility" : "visibility_off", shortcut: store.hideShortcut ? "Alt+O" : "",
                       enabled: store.hideShortcut, run: () => store.toggleCollections()});
            rows.push({text: Language.tr("Desagrupar", "Ungroup"), icon: "grid_view", run: () => store.ungroup()});
        }
        rows.push({text: Language.tr("Ordenar por", "Sort by"), icon: "sort", children: sortMenu()});
        rows.push({text: Language.tr("Widgets", "Widgets"), icon: "widgets", children: Widgets.IDS.map(id => ({
            text: Widgets.title(id, Language),
            checked: store.widgetEnabled(id),
            run: () => store.setWidgetEnabled(id, !store.widgetEnabled(id))
        }))});
        rows.push({text: Language.tr("Opciones del escritorio…", "Desktop options…"), icon: "tune", run: () => store.settingsRequested()});
        rows.push(separator());
        rows.push({text: Language.tr("Abrir en el terminal", "Open in terminal"), icon: "terminal", run: () => store.openTerminal("")});
        rows.push({text: Language.tr("Abrir la carpeta Escritorio", "Open Desktop folder"), icon: "folder_open", run: () => store.openFolder()});
        rows.push(separator());
        rows.push({text: Language.tr("Ajustes de pantalla", "Display settings"), icon: "monitor", run: () => store.displaySettings()});
        rows.push({text: Language.tr("Cambiar fondo de pantalla", "Change wallpaper"), icon: "wallpaper", run: () => store.changeWallpaper()});
        return rows;
    }

    function styleMenu() {
        return Countdowns.STYLES.map(id => ({
            text: Countdowns.styleLabel(id, Language),
            checked: store.widgetEnabled("countdowns") && store.countdownStyle === id,
            run: () => store.setCountdownStyle(id)
        }));
    }
    // What only the countdowns have.
    function countdownRows() {
        return [
            {text: Language.tr("Estilo", "Style"), icon: "style", children: styleMenu()},
            {text: Language.tr("Cuentas visibles", "Visible countdowns"), icon: "checklist", children: store.countdowns.map(item => {
                const visible = !store.countdownHidden.includes(item.id);
                // The last one stays: without any there is no widget to click on.
                return {text: item.name, checked: visible, enabled: !visible || store.visibleCountdowns.length > 1,
                        run: () => store.setCountdownVisible(item.id, !visible)};
            })}
        ];
    }
    function focusRows() {
        const focus = store.focus, chosen = focus.task?.id ?? "";
        const rows = [
            {text: !focus.active ? Language.tr("Empezar", "Start") : focus.paused ? Language.tr("Continuar", "Resume") : Language.tr("Pausar", "Pause"),
             icon: focus.active && !focus.paused ? "pause" : "play_arrow", run: () => focus.toggle()},
            {text: Language.tr("Tarea", "Task"), icon: "task_alt", children: [
                {text: Language.tr("Ninguna", "None"), checked: !chosen, run: () => focus.choose(null)}
            ].concat((store.tasks || []).slice(0, 12).map(task => ({text: task.title, checked: task.id === chosen, run: () => focus.choose(task)})))}
        ];
        if (focus.active)
            rows.splice(1, 0, {text: Language.tr("Terminar", "Stop"), icon: "stop", run: () => focus.stop()});
        return rows;
    }
    // The languages, each with what it has to review.
    function englishLists() {
        return (store.english?.lists ?? []).map(list => ({text: list.name, checked: list.chosen, shortcut: list.left ? String(list.left) : "",
            run: () => store.updateWidget("english", {file: list.file})}));
    }
    function englishRows() {
        const english = store.english;
        const choices = (list, label, value, key) => list.map(id => ({text: label(id, Language), checked: value === id,
            run: () => store.updateWidget("english", {[key]: id})}));
        const lists = englishLists();
        return [].concat(lists.length > 1 ? {text: Language.tr("Idioma", "Language"), icon: "translate", children: lists} : [],
            {text: Language.tr("Estilo", "Style"), icon: "style", children: choices(English.STYLES, English.styleLabel, english.look, "style")},
            english.mixed ? {text: Language.tr("Qué mostrar", "What to show"), icon: "checklist", children: choices(English.GROUPS, English.groupLabel, english.group, "group")} : []);
    }
    function widgetRows(id) {
        if (id === "english-lists")
            return englishLists();
        const own = id === "countdowns" ? countdownRows()
            : id === "focus" ? focusRows()
            : id === "english" ? englishRows()
            : id === "today" ? [{text: Language.tr("Nueva tarea con detalles…", "New task with details…"), icon: "add_task", run: () => store.calendarRequested()}] : [];
        // The card asks, and what is asked only leaves with an answer.
        const english = id === "english" ? store.english : null;
        const word = !english ? [{text: Language.tr("Actualizar", "Refresh"), icon: "refresh", run: () => store.widgetRefreshRequested(id)}]
            : [].concat(english.look === "card" && english.face !== "browse" ? []
                    : {text: english.look === "list" ? Language.tr("Otras palabras", "Other words") : Language.tr("Otra palabra", "Another word"), icon: "refresh", run: () => english.renew()},
                english.look === "card" && english.review?.counts?.today > 0 ? {text: Language.tr("Deshacer la última respuesta", "Undo the last answer"), icon: "undo", run: () => english.undo()} : []);
        return own.concat([
            {text: Language.tr("Tamaño de los widgets", "Widget size"), icon: "format_size", children: Object.keys(Countdowns.SIZES).map(size => ({
                text: Countdowns.sizeLabel(size, Language),
                checked: store.widgetSize === size,
                run: () => store.setWidgetSize(size)
            }))},
            separator()
        ], word, [
            id === "english" ? {text: Language.tr("Abrir los apuntes", "Open the notes"), icon: "open_in_new", run: () => store.english.openFile()}
                : {text: Language.tr("Abrir TickTick", "Open TickTick"), icon: "open_in_new", run: () => store.openTickTick()},
            separator(),
            {text: Language.tr("Opciones del widget…", "Widget options…"), icon: "tune", run: () => store.widgetOptionsRequested(id)},
            {text: Language.tr("Ocultar", "Hide"), icon: "visibility_off", run: () => store.setWidgetEnabled(id, false)}
        ]);
    }

    function itemRows() {
        const names = surface.selectedNames();
        const single = names.length === 1 ? surface.byName[names[0]] : null;
        const rows = [
            {text: Language.tr("Abrir", "Open"), icon: "open_in_new", shortcut: Language.tr("Intro", "Enter"), run: () => store.open(names)}
        ];
        if (single && single.dir)
            rows.push({text: Language.tr("Abrir en el terminal", "Open in terminal"), icon: "terminal", run: () => store.openTerminal(single.name)});
        rows.push(separator());
        rows.push({text: Language.tr("Cortar", "Cut"), icon: "content_cut", shortcut: "Ctrl+X", run: () => store.cut(names)});
        rows.push({text: Language.tr("Copiar", "Copy"), icon: "content_copy", shortcut: "Ctrl+C", run: () => store.copy(names)});
        rows.push({text: Language.tr("Copiar ruta", "Copy path"), icon: "link", run: () => store.copyPath(names)});
        if (single)
            rows.push({text: Language.tr("Renombrar", "Rename"), icon: "edit", shortcut: "F2", enabled: !single.broken || single.link, run: () => surface.beginRename(single.name)});
        rows.push(separator());
        if (single)
            rows.push({text: Language.tr("Mostrar en el gestor de archivos", "Show in file manager"), icon: "folder_open", run: () => store.reveal(single.name)});
        if (store.organized && names.some(name => store.excluded.includes(name)))
            rows.push({text: Language.tr("Devolver a su colección", "Return to its collection"), icon: "move_down",
                       run: () => store.setLayout(undefined, undefined, store.excluded.filter(name => !names.includes(name)))});
        rows.push({text: Language.tr("Mover a la papelera", "Move to trash"), icon: "delete", shortcut: Language.tr("Supr", "Del"), destructive: true, run: () => store.trash(names)});
        return rows;
    }

    function collectionRows(category) {
        const folded = !!store.collapsed[category];
        return [
            {text: folded ? Language.tr("Expandir", "Expand") : Language.tr("Contraer", "Collapse"), icon: folded ? "unfold_more" : "unfold_less", run: () => store.toggleCollapsed(category)},
            {text: Language.tr("Ordenar por", "Sort by"), icon: "sort", children: sortMenu()},
            separator(),
            {text: Language.tr("Ocultar colecciones", "Hide collections"), icon: "visibility_off", shortcut: store.hideShortcut ? "Alt+O" : "", enabled: store.hideShortcut, run: () => store.toggleCollections()},
            {text: Language.tr("Desagrupar", "Ungroup"), icon: "grid_view", run: () => store.ungroup()},
            {text: Language.tr("Opciones del escritorio…", "Desktop options…"), icon: "tune", run: () => store.settingsRequested()}
        ];
    }
}
