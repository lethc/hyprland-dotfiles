pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services/DesktopLayout.js" as Layout
import "../../services/DesktopWidgets.js" as Widgets

// Desktop icons over the wallpaper: selection, rubber band, dragging with a
// stacked preview, inline rename, keyboard actions and organiser collections.
// Menus belong to the window; this item only requests them.
FocusScope {
    id: surface

    required property var store
    property bool showIcons: true
    // The TickTick widgets of this monitor.
    property var widgets: Widgets.IDS
    // The monitor's name: each one may keep its own places.
    property string output: ""
    readonly property var positions: store.positionsOn(output)
    // Where they are; windows can be kept beside them.
    readonly property var widgetRests: Object.values(board.rests)
    // Writing in one of them.
    readonly property bool typing: board.typing

    // Menus are drawn by DesktopWindow. `cell` is where new files should land.
    signal menuRequested(string kind, real x, real y, var cell)
    signal collectionMenuRequested(string category, real x, real y)
    signal widgetMenuRequested(string id, real x, real y)
    // A left click ended on the desktop: the window may claim the keyboard.
    signal interacted()

    readonly property real iconSize: Layout.iconSize(store.iconSizeIndex)
    readonly property var cellSize: Layout.cell(store.iconSizeIndex)
    readonly property var parts: Layout.partition(store.items, store.settings)
    readonly property bool collectionsShown: store.organized && !store.collectionsHidden && showIcons
    readonly property var collectionGeometry: collectionsShown
        ? Layout.collectionLayout(parts.collections, width, height, cellSize, store.collapsed)
        : ({rects: [], freeWidth: width})
    readonly property real freeWidth: collectionGeometry.freeWidth
    readonly property var dims: Layout.grid(freeWidth, height, cellSize)
    // Hidden collections hide their files too; the grid keeps the rest.
    readonly property var loose: showIcons ? parts.loose : []
    readonly property var blocked: Object.assign({}, ...widgetRests.map(rect => Layout.cellsUnder(rect, cellSize, dims)))
    readonly property var arrangement: Layout.arrange(loose, positions, store.orderOn(output), store.autoArrange, dims, store.sort, blocked)
    readonly property var cells: arrangement.cells
    readonly property var occupant: {
        const result = {};
        for (const name in cells)
            result[Layout.key(cells[name].col, cells[name].row)] = name;
        return result;
    }
    readonly property var byName: {
        const result = {};
        for (const item of store.items)
            result[item.name] = item;
        return result;
    }
    readonly property var visibleItems: {
        let result = loose.slice();
        if (collectionsShown)
            for (const group of parts.collections)
                result = result.concat(group.items);
        return result;
    }
    readonly property var cutNames: store.cutNames

    property var selected: ({})
    property string anchorName: ""
    property string renamingName: ""
    property bool dragging: false
    property bool banding: false
    property var dragSet: ({})
    property var dragNames: []
    property string dropFolder: ""
    property string dropCollection: ""
    property var pressTile: null
    property point pressPoint: Qt.point(0, 0)
    property bool pressWasSelected: false
    property rect band: Qt.rect(0, 0, 0, 0)
    property var bandBase: ({})
    property point bandStart: Qt.point(0, 0)
    property bool bandArmed: false
    property var pending: null
    property var pendingMenu: null

    function releaseMenu() {
        const request = pendingMenu;
        pendingMenu = null;
        if (request)
            menuRequested(request.kind, request.x, request.y, request.cell);
    }

    function iconSource(item) { return store.iconSource(item); }
    function categoryTitle(id) {
        const titles = {
            apps: Language.tr("Aplicaciones", "Applications"),
            documents: Language.tr("Documentos", "Documents"),
            pictures: Language.tr("Imágenes", "Pictures"),
            videos: Language.tr("Vídeos", "Videos"),
            music: Language.tr("Música", "Music"),
            folders: Language.tr("Carpetas", "Folders"),
            others: Language.tr("Otros", "Others")
        };
        return titles[id] || id;
    }

    // ------------------------------------------------------------ selection
    function selectedNames() {
        return visibleItems.map(item => item.name).filter(name => selected[name]);
    }
    function selectOnly(names) {
        const next = {};
        for (const name of names) next[name] = true;
        selected = next;
        anchorName = names.length ? names[names.length - 1] : "";
    }
    function toggle(name) {
        const next = Object.assign({}, selected);
        if (next[name]) delete next[name];
        else next[name] = true;
        selected = next;
        anchorName = name;
    }
    function selectAll() { selectOnly(visibleItems.map(item => item.name)); }
    function clearSelection() { selected = {}; anchorName = ""; }

    // --------------------------------------------------------- tile gestures
    function iconPressed(tile, event) {
        store.activeOutput = output;
        surface.takeFocus();
        const name = tile.item.name;
        const p = tile.mapToItem(surface, event.x, event.y);
        if (renamingName && renamingName !== name)
            renamingName = "";
        if (event.button === Qt.RightButton) {
            if (!selected[name])
                selectOnly([name]);
            // Menus open on release so the pointer grab ends on the desktop.
            pendingMenu = {kind: "item", x: p.x, y: p.y, cell: null};
            return;
        }
        pressWasSelected = !!selected[name];
        if (event.modifiers & Qt.ControlModifier)
            toggle(name);
        else if (event.modifiers & Qt.ShiftModifier) {
            const next = Object.assign({}, selected);
            next[name] = true;
            selected = next;
        }
        else if (!selected[name])
            selectOnly([name]);
        pressTile = tile;
        pressPoint = p;
    }
    function iconMoved(tile, event) {
        if (!pressTile)
            return;
        const p = tile.mapToItem(surface, event.x, event.y);
        if (!dragging && Math.hypot(p.x - pressPoint.x, p.y - pressPoint.y) > 6 && selected[tile.item.name])
            startDrag(tile.item.name);
        if (dragging)
            updateDrag(p);
    }
    function iconReleased(tile, event) {
        if (event.button === Qt.RightButton) {
            releaseMenu();
            return;
        }
        if (dragging) {
            drop(tile.mapToItem(surface, event.x, event.y));
        } else if (event.button === Qt.LeftButton && pressTile && pressWasSelected && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) {
            selectOnly([tile.item.name]);
        }
        pressTile = null;
        interacted();
    }
    function openSelection() {
        const names = selectedNames();
        if (names.length)
            store.open(names);
    }

    // ----------------------------------------------------------------- drag
    function startDrag(anchor) {
        const names = selectedNames();
        names.sort((a, b) => a === anchor ? -1 : b === anchor ? 1 : 0);
        const set = {};
        for (const name of names) set[name] = true;
        dragNames = names;
        dragSet = set;
        anchorName = anchor;
        ghost.items = names.map(name => byName[name]).filter(Boolean);
        dragging = true;
    }
    function updateDrag(p) {
        // A single icon stays under the pointer; a stack hangs below and to the
        // right of it so the folder or cell under the pointer stays visible.
        ghost.x = ghost.stacked ? p.x + 6 : p.x - ghost.width / 2;
        ghost.y = ghost.stacked ? p.y + 6 : p.y - iconSize / 2 - 8;
        let folder = "", group = "";
        const rect = collectionAt(p);
        if (rect) {
            const view = collectionView(rect.id);
            const entry = view ? view.entryAt(p.x - rect.x, p.y - rect.y) : null;
            if (entry && entry.dir && !dragSet[entry.name])
                folder = entry.name;
            else
                group = rect.id;
        } else if (p.x < freeWidth) {
            const c = Layout.cellAt(p.x, p.y, cellSize, dims);
            const name = occupant[Layout.key(c.col, c.row)];
            const r = Layout.cellRect(c.col, c.row, cellSize);
            if (name && byName[name] && byName[name].dir && !dragSet[name] && Layout.intersects(r, {x: p.x, y: p.y, w: 1, h: 1}))
                folder = name;
        }
        dropFolder = folder;
        dropCollection = group;
    }
    function drop(p) {
        const names = dragNames.slice();
        if (dropFolder) {
            store.moveInto(names, dropFolder);
        } else if (dropCollection) {
            // Files pulled out of this collection may return to it.
            const back = names.filter(name => byName[name] && byName[name].kind === dropCollection);
            if (back.length)
                store.setLayout(undefined, undefined, store.excluded.filter(name => !back.includes(name)));
        } else {
            dropOnGrid(names, p);
        }
        endDrag();
    }
    function dropOnGrid(names, p) {
        const target = Layout.cellAt(Math.min(p.x, freeWidth - 1), p.y, cellSize, dims);
        let excluded;
        if (store.organized) {
            const fromCollections = names.filter(name => !cells[name] && byName[name]);
            if (fromCollections.length)
                excluded = store.excluded.concat(fromCollections.filter(name => !store.excluded.includes(name)));
        }
        if (store.autoArrange) {
            const current = Object.keys(cells).sort((a, b) => (cells[a].col * dims.rows + cells[a].row) - (cells[b].col * dims.rows + cells[b].row));
            for (const name of names)
                if (!current.includes(name)) current.push(name);
            store.setLayout(undefined, Layout.moveAuto(current, names, Layout.orderAt(target, dims, blocked)), excluded, output);
        } else {
            const moved = Layout.moveFree(cells, names, anchorName, target, dims, blocked);
            store.setLayout(Object.assign({}, positions, moved), undefined, excluded, output);
        }
    }
    function endDrag() {
        dragging = false;
        dragNames = [];
        dragSet = {};
        dropFolder = "";
        dropCollection = "";
        ghost.items = [];
        pressTile = null;
    }
    function cancelDrag() {
        if (dragging)
            endDrag();
        pressTile = null;
    }

    // The desktop is a focus scope: without this, a widget's text field would
    // get the keyboard back.
    function takeFocus() {
        board.stopTyping();
        surface.forceActiveFocus();
    }
    // A press on a widget, which has its own drag and menu.
    function widgetPressed() {
        store.activeOutput = output;
        surface.takeFocus();
        renamingName = "";
        clearSelection();
    }

    // ------------------------------------------------- background gestures
    function backgroundPressed(source, event) {
        store.activeOutput = output;
        surface.takeFocus();
        renamingName = "";
        const p = source.mapToItem(surface, event.x, event.y);
        if (event.button === Qt.RightButton) {
            clearSelection();
            const c = p.x < freeWidth ? Layout.cellAt(p.x, p.y, cellSize, dims) : null;
            pendingMenu = {kind: "desktop", x: p.x, y: p.y, cell: c ? [c.col, c.row] : null};
            return;
        }
        bandBase = event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier) ? Object.assign({}, selected) : {};
        if (!(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
            clearSelection();
        bandStart = p;
        bandArmed = true;
    }
    function backgroundMoved(source, event) {
        if (!bandArmed)
            return;
        const p = source.mapToItem(surface, event.x, event.y);
        if (!banding && Math.hypot(p.x - bandStart.x, p.y - bandStart.y) < 4)
            return;
        banding = true;
        band = Qt.rect(Math.min(p.x, bandStart.x), Math.max(0, Math.min(p.y, bandStart.y)), Math.abs(p.x - bandStart.x), Math.abs(p.y - bandStart.y));
        const next = Object.assign({}, bandBase);
        for (const name in cells) {
            const r = Layout.cellRect(cells[name].col, cells[name].row, cellSize);
            // Hit the visible artwork and label, not the empty cell padding.
            if (Layout.intersects({x: r.x + 10, y: r.y + 6, w: r.w - 20, h: r.h - 12}, {x: band.x, y: band.y, w: band.width, h: band.height}))
                next[name] = true;
        }
        selected = next;
    }
    function backgroundReleased(source, event) {
        if (event.button === Qt.RightButton)
            releaseMenu();
        else
            interacted();
        bandArmed = false;
        banding = false;
    }

    // --------------------------------------------------------------- rename
    function beginRename(name) {
        if (!byName[name])
            return;
        selectOnly([name]);
        renamingName = name;
    }
    function commitRename(name, text) {
        if (renamingName !== name)
            return;
        renamingName = "";
        const value = String(text).trim();
        if (value && value !== name)
            store.rename(name, value);
        surface.takeFocus();
    }
    function cancelRename() {
        renamingName = "";
        surface.takeFocus();
    }

    // --------------------------------------------------------- collections
    function collectionAt(p) {
        for (const r of collectionGeometry.rects)
            if (p.x >= r.x && p.x < r.x + r.w && p.y >= r.y && p.y < r.y + r.h)
                return r;
        return null;
    }
    function collectionView(id) {
        for (let i = 0; i < collectionRepeater.count; ++i) {
            const item = collectionRepeater.itemAt(i);
            if (item && item.category === id)
                return item;
        }
        return null;
    }
    function collectionMenu(collection, button) {
        const p = button.mapToItem(surface, 0, button.height + 4);
        collectionMenuRequested(collection.category, p.x, p.y);
    }

    // ------------------------------------------------------------ keyboard
    function moveFocus(dc, dr) {
        const current = anchorName && cells[anchorName] ? cells[anchorName] : null;
        if (!current) {
            const first = Object.keys(cells).sort((a, b) => (cells[a].col * dims.rows + cells[a].row) - (cells[b].col * dims.rows + cells[b].row))[0];
            if (first) selectOnly([first]);
            return;
        }
        let best = "", bestScore = Infinity;
        for (const name in cells) {
            const c = cells[name];
            const along = dc ? (c.col - current.col) * dc : (c.row - current.row) * dr;
            if (along <= 0) continue;
            const across = dc ? Math.abs(c.row - current.row) : Math.abs(c.col - current.col);
            const score = along * 10 + across * 11;
            if (score < bestScore) { bestScore = score; best = name; }
        }
        if (best) selectOnly([best]);
    }
    Keys.onPressed: event => {
        // The keys a widget's text field leaves are not for the icons.
        if (typing)
            return;
        const ctrl = event.modifiers & Qt.ControlModifier;
        const names = selectedNames();
        if (event.key === Qt.Key_Escape) {
            if (dragging) cancelDrag(); else clearSelection();
        } else if (ctrl && event.key === Qt.Key_A) selectAll();
        else if (ctrl && event.key === Qt.Key_C) store.copy(names);
        else if (ctrl && event.key === Qt.Key_X) store.cut(names);
        else if (ctrl && event.key === Qt.Key_V) store.paste(null);
        else if (ctrl && event.modifiers & Qt.ShiftModifier && event.key === Qt.Key_N) store.newFolder(null);
        else if (event.key === Qt.Key_Delete) store.trash(names);
        else if (event.key === Qt.Key_F2 && names.length === 1) beginRename(names[0]);
        else if (event.key === Qt.Key_F5) store.refresh();
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) openSelection();
        else if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_O) store.toggleCollections();
        else if (event.key === Qt.Key_Left) moveFocus(-1, 0);
        else if (event.key === Qt.Key_Right) moveFocus(1, 0);
        else if (event.key === Qt.Key_Up) moveFocus(0, -1);
        else if (event.key === Qt.Key_Down) moveFocus(0, 1);
        else return;
        event.accepted = true;
    }

    // ------------------------------------------------- created and pasted
    // With the icons on several monitors, only the one in use places and
    // renames a new file; the others just show it.
    readonly property bool takesNew: showIcons && store.placesNewFiles(output)
    function placeNew(names, cell, rename) {
        pending = {names: names, cell: cell, rename: rename};
        applyPending();
    }
    function applyPending() {
        if (!pending)
            return;
        const ready = pending.names.filter(name => byName[name]);
        if (ready.length < pending.names.length)
            return;
        const request = pending;
        pending = null;
        if (request.cell && !store.autoArrange && ready.every(name => cells[name])) {
            const target = {col: request.cell[0], row: request.cell[1]};
            store.setLayout(Object.assign({}, positions, Layout.moveFree(cells, ready, ready[0], target, dims, blocked)), undefined, undefined, output);
        }
        selectOnly(ready);
        if (request.rename && ready.length === 1)
            Qt.callLater(() => surface.beginRename(ready[0]));
    }
    // Free placement: remember where unplaced files landed so later files take
    // the next free cell instead of shifting existing icons.
    onArrangementChanged: if (!store.autoArrange && showIcons) persistTimer.restart()
    Timer {
        id: persistTimer
        interval: 600
        onTriggered: {
            if (surface.pending || surface.dragging || surface.store.autoArrange || !surface.store.ownsIcons(surface.output))
                return;
            const missing = {};
            let any = false;
            for (const name in surface.cells) {
                if (!surface.positions[name]) {
                    missing[name] = [surface.cells[name].col, surface.cells[name].row];
                    any = true;
                }
            }
            if (any)
                surface.store.setLayout(Object.assign({}, surface.positions, missing), undefined, undefined, surface.output);
        }
    }

    Connections {
        target: surface.store
        function onItemsChanged() {
            surface.applyPending();
            // Drop selections of files that disappeared.
            const next = {};
            let changed = false;
            for (const name in surface.selected) {
                if (surface.byName[name]) next[name] = true;
                else changed = true;
            }
            if (changed) surface.selected = next;
            if (surface.renamingName && !surface.byName[surface.renamingName]) surface.renamingName = "";
        }
        function onCreated(name, rename, cell) { if (surface.takesNew) surface.placeNew([name], cell, rename); }
        function onPasted(names, cell) { if (surface.takesNew) surface.placeNew(names, cell, false); }
        function onRenamed(from, to) {
            if (surface.selected[from]) {
                const next = Object.assign({}, surface.selected);
                delete next[from];
                next[to] = true;
                surface.selected = next;
            }
        }
    }

    // --------------------------------------------------------------- scene
    MouseArea {
        id: background
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: event => surface.backgroundPressed(background, event)
        onPositionChanged: event => surface.backgroundMoved(background, event)
        onReleased: event => surface.backgroundReleased(background, event)
    }

    ListModel { id: looseModel }
    onLooseChanged: Layout.syncNames(looseModel, loose.map(item => item.name))
    Component.onCompleted: {
        Layout.syncNames(looseModel, loose.map(item => item.name));
        Layout.syncNames(collectionModel, collectionGeometry.rects.map(r => r.id));
    }

    Repeater {
        model: looseModel
        DesktopIcon {
            id: icon
            required property string name
            objectName: "desktop-icon-" + name
            readonly property var cell: surface.cells[name] || ({col: 0, row: 0})
            // Animate rearrangements, never the first placement.
            property bool settled: false
            Component.onCompleted: Qt.callLater(() => icon.settled = true)
            item: surface.byName[name] || null
            controller: surface
            iconSize: surface.iconSize
            labelStyle: surface.store.labelStyle || "classic"
            width: surface.cellSize.w
            height: surface.cellSize.h
            x: Layout.MARGIN + cell.col * surface.cellSize.w
            y: Layout.MARGIN + cell.row * surface.cellSize.h
            selected: !!surface.selected[name]
            dimmed: surface.dragging && !!surface.dragSet[name] || surface.cutNames.includes(name)
            dropTarget: surface.dropFolder === name
            renaming: surface.renamingName === name
            Behavior on x { enabled: icon.settled && !surface.dragging; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: icon.settled && !surface.dragging; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    readonly property var rectById: {
        const result = {};
        for (const r of collectionGeometry.rects) result[r.id] = r;
        return result;
    }
    ListModel { id: collectionModel }
    onCollectionGeometryChanged: Layout.syncNames(collectionModel, collectionGeometry.rects.map(r => r.id))

    Repeater {
        id: collectionRepeater
        model: collectionModel
        DesktopCollection {
            required property string name
            readonly property var rect: surface.rectById[name] || ({x: 0, y: 0, w: 0, h: 0, perRow: 1})
            readonly property var group: surface.parts.collections.find(entry => entry.id === name)
            category: name
            title: surface.categoryTitle(name)
            entries: group ? Layout.sorted(group.items, surface.store.sort) : []
            controller: surface
            x: rect.x
            y: rect.y
            width: rect.w
            height: rect.h
            cellWidth: Math.floor((rect.w - 16) / rect.perRow)
            cellHeight: surface.cellSize.h
            iconSize: surface.iconSize
            collapsed: !!surface.store.collapsed[name]
            dropTarget: surface.dragging && surface.dropCollection === name
            Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    WidgetBoard {
        id: board
        objectName: "desktop-widgets"
        store: surface.store
        controller: surface
        output: surface.output
        allowed: surface.widgets
        // Beside the collections, which fill the right edge.
        width: surface.freeWidth
        height: surface.height
        z: dragged ? 50 : 0
        onMenuRequested: (id, x, y) => surface.widgetMenuRequested(id, x, y)
    }

    Rectangle {
        visible: surface.banding
        x: surface.band.x
        y: surface.band.y
        width: surface.band.width
        height: surface.band.height
        color: Theme.alpha(Theme.accent, .18)
        border.width: 1
        border.color: Theme.alpha(Theme.accent, .85)
        radius: DesktopStyle.i3 ? 0 : 2
    }

    DesktopDragGhost {
        id: ghost
        objectName: "desktop-drag-ghost"
        controller: surface
        iconSize: surface.iconSize
        visible: surface.dragging
        z: 100
    }
}
