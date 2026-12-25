pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import QtQuick
import "ControlCatalog.js" as Catalog
import "ControlLayout.js" as Layout
import "../services/AudioMixerLogic.js" as Audio

Scope {
    id: state
    property var snapshot: ({})
    property bool ready: false
    property string error: ""
    property bool editing: false
    onEditingChanged: {
        // Ajustes rápidos takes over, and has its own end.
        if (editing)
            barEditing = false;
        BarLayout.setUnlocked(editing);
    }
    signal editingFinished
    // Editing from the bar's own menu, with its gallery. It ends by itself once nothing has touched the
    // bar or the gallery for a while; editing from Ajustes rápidos or Settings ends when those close.
    property bool barEditing: false
    // What is being touched, by name: the pointer on a bar or on the gallery, a pressed control, a menu.
    property var barTouches: ({})
    readonly property bool barTouched: Object.keys(barTouches).length > 0
    function editBar() {
        BarLayout.setUnlocked(true);
        barEditing = BarLayout.unlocked;
    }
    function touchBar(name, touching) {
        if (touching === !!barTouches[name])
            return;
        const next = Object.assign({}, barTouches);
        if (touching)
            next[name] = true;
        else
            delete next[name];
        barTouches = next;
    }
    // Something was done without the pointer, such as typing in the gallery's search.
    function barActivity() {
        if (barIdle.running)
            barIdle.restart();
    }
    Timer {
        id: barIdle
        objectName: "bar-idle"
        interval: 4000
        running: state.barEditing && !state.barTouched && !state.drag
        onTriggered: state.finishEditing()
    }
    Connections {
        target: BarLayout
        // Locked from somewhere else, such as Settings.
        function onUnlockedChanged() {
            if (!BarLayout.unlocked && state.barEditing)
                state.finishEditing();
        }
    }
    function finishEditing() {
        if (!editing && !barEditing && !BarLayout.unlocked && !drag)
            return;
        barEditing = false;
        if (drag)
            cancelDrag("edit mode finished");
        editing = false;
        BarLayout.setUnlocked(false);
        editingFinished();
    }
    property bool leftControl: false
    property bool rightControl: false
    readonly property bool controlHeld: leftControl || rightControl
    function modifier(side, pressed) {
        if (!["left", "right"].includes(side))
            return;
        const left = side === "left" ? pressed : leftControl;
        const right = side === "right" ? pressed : rightControl;
        leftControl = left;
        rightControl = right;
    }

    property int dragSerial: 0
    property var drag: null
    property var lastDragEnd: null
    property var regions: ({})
    readonly property var playback: Pipewire.nodes.values.filter(node => Audio.isPlayback(node))
    // As text, so a sound that starts and changes no group leaves the controls as they are.
    readonly property string audioGroupsText: JSON.stringify(Audio.groups(playback))
    readonly property var audioGroups: JSON.parse(audioGroupsText)
    readonly property var catalog: {
        const values = Catalog.base(Language.english);
        Applications.entries.forEach(app => values.push({
                id: "app:" + app.id,
                name: app.name,
                icon: app.icon,
                category: Language.tr("Aplicaciones", "Applications"),
                kind: "app",
                shape: "square"
            }));
        audioGroups.forEach(app => values.push({
                id: "audio:" + app.appId,
                name: app.appName,
                icon: app.iconName || "audio-x-generic",
                category: Language.tr("Audio de aplicaciones", "Application audio"),
                kind: "audio",
                shape: "wide"
            }));
        const seen = new Set();
        Mpris.players.values.forEach(player => {
            const id = "player:" + (player.desktopEntry || player.identity);
            if (!seen.has(id)) {
                seen.add(id);
                values.push({
                    id,
                    name: player.identity,
                    icon: player.desktopEntry || "play_arrow",
                    category: Language.tr("Reproducción", "Playback"),
                    kind: "player",
                    shape: "square"
                });
            }
        });
        Object.values(snapshot.remembered || {}).forEach(meta => {
            if (!values.some(v => v.id === meta.id))
                values.push(Object.assign({}, meta, {
                    offline: true
                }));
        });
        return values;
    }
    readonly property var panelIds: Layout.order(snapshot, catalog.map(c => c.id), "panel")
    readonly property var barIds: Layout.order(snapshot, catalog.map(c => c.id), "bar")
    signal geometryRequested
    signal dragStarted(string output)
    signal dragCompleted(string place)
    signal barDrop(string id, string output, real globalX)
    PwObjectTracker {
        objects: state.playback
    }
    function meta(id) {
        return catalog.find(c => c.id === id) || null;
    }
    function managed(key) {
        return !!meta(Layout.controlId(key));
    }
    function barIdsFor(output) {
        const fallback = BarLayout.arrange(barIds.map(Layout.barKey)).map(Layout.controlId);
        return Layout.monitorIds(snapshot, output, fallback).filter(id => !!meta(id));
    }
    function inBar(id, output = "") {
        return output && Object.prototype.hasOwnProperty.call(snapshot.monitorBars || {}, output) ? snapshot.monitorBars[output].includes(id) : Layout.inPlace(snapshot, id, "bar");
    }
    function arrangeBar(keys, output) {
        return Layout.monitorOrder(snapshot, output, keys);
    }
    function moveBarControl(output, id, before = "", enabled = true) {
        if (!ready || !meta(id))
            return;
        const next = Layout.monitorMove(snapshot, output, id, before, enabled, barIdsFor(output));
        if (next)
            save(Layout.configure(next, id, {}, meta(id)));
    }
    function placeFromMonitor(output, id, place) {
        if (!ready || !meta(id) || !["bar", "panel", "gallery"].includes(place))
            return;
        if (place === "bar") {
            const next = Layout.monitorMove(snapshot, output, id, "", true, barIdsFor(output));
            const globalBar = Layout.inPlace(snapshot, id, "bar");
            if (next)
                save(Layout.configure(next, id, {
                    location: globalBar ? "bar" : "gallery"
                }, meta(id)));
            return;
        }
        if (!snapshot.monitorBars) {
            move(id, place);
            return;
        }
        const globalBar = Layout.inPlace(snapshot, id, "bar");
        const next = Layout.monitorMove(snapshot, output, id, "", false, barIdsFor(output));
        if (next)
            save(Layout.configure(next, id, {
                location: globalBar ? (place === "panel" ? "both" : "bar") : place
            }, meta(id)));
    }
    function resetMonitorBar(output) {
        if (ready)
            save(Layout.resetMonitor(snapshot, output));
    }

    function location(id) {
        return Layout.location(snapshot, id);
    }
    function shape(id) {
        return Layout.shape(snapshot, id, meta(id));
    }
    function controlIdForKey(key) {
        return Layout.controlId(key);
    }
    function barKey(id) {
        return Layout.barKey(id);
    }
    function save(next) {
        if (!ready || !next)
            return;
        snapshot = next;
        error = "";
        storage.setText(JSON.stringify(next, null, 2) + "\n");
    }
    function move(id, place, before = "") {
        if (meta(id))
            save(Layout.move(snapshot, id, place, before, meta(id)));
    }
    // Changes where a control lives without moving it within the bar order.
    function setLocation(id, place) {
        if (meta(id))
            save(Layout.configure(snapshot, id, {
                location: place
            }, meta(id)));
    }
    function resize(id, shape) {
        if (meta(id))
            save(Layout.configure(snapshot, id, {
                shape
            }, meta(id)));
    }
    function setRegion(output, name, rect) {
        regions = Object.assign({}, regions, {
            [output]: Object.assign({}, regions[output] || {}, {
                [name]: rect
            })
        });
    }
    function removeOutput(output) {
        const next = Object.assign({}, regions);
        delete next[output];
        regions = next;
        touchBar("bar:" + output, false);
        touchBar("menu:" + output, false);
        touchBar("gallery:" + output, false);
        if (drag?.output === output)
            cancelDrag();
    }
    function beginDrag(id, source, output, x, y) {
        if (!ready || !meta(id) || (source === "bar" && !BarLayout.unlocked))
            return;
        drag = {
            id,
            source,
            barOnly: source === "bar-gallery" || (source === "bar" && !editing),
            output,
            x,
            y,
            landing: null,
            token: ++dragSerial
        };
        updateDrag(x, y);
        // A pointer gesture alone must not enter edit mode and unlock the bar.
        dragStarted(output);
    }
    function updateDrag(x, y) {
        if (!drag)
            return;
        const target = destination(x, y);
        // Only the pointer changes it: the controls that make room must not.
        const grid = target.place === "panel" && !barLocked(drag, target) ? regions[target.output]?.grid : null;
        const spot = grid ? Layout.landing(panelIds.map(id => ({
                    id,
                    shape: shape(id)
                })), grid.width, {
            id: drag.id,
            shape: shape(drag.id)
        }, x - grid.x, y - grid.y) : null;
        drag = Object.assign({}, drag, {
            x,
            y,
            landing: spot ? {
                output: target.output,
                before: spot.before
            } : null
        });
    }
    // The bar may be locked, and then nothing that changes it is accepted.
    function barLocked(request, target) {
        return !BarLayout.unlocked && (request.source === "bar" || target.place === "bar" || (request.source !== target.place && inBar(request.id)));
    }
    // What letting go now would do: "panel", "bar", "gallery", "locked" or "none"; "" with nothing carried.
    readonly property string dragEffect: {
        if (!drag)
            return "";
        const target = destination(drag.x, drag.y);
        if (target.place === "gallery" && drag.source.endsWith("gallery"))
            return "none";
        return barLocked(drag, target) ? "locked" : target.place;
    }
    function cancelDrag(reason = "cancelled") {
        if (drag)
            lastDragEnd = Object.assign({}, drag, {
                target: "cancel",
                reason
            });
        drag = null;
        dragCompleted("cancel");
    }
    function destination(x, y) {
        const target = Layout.dropTarget(regions, x, y);
        return drag?.barOnly && target.place === "panel" ? {
            place: "gallery",
            output: ""
        } : target;
    }
    function finishDrag(x, y) {
        if (!drag)
            return;
        if (x !== drag.x || y !== drag.y)
            updateDrag(x, y);
        // Keep delegates alive until the pointer release has finished, and
        // reject any deferred drop whose gesture was explicitly cancelled.
        drag = Object.assign({}, drag, {
            released: true
        });
        const request = Object.assign({}, drag, {
            x,
            y
        });
        const target = destination(x, y);
        if (request.source === "bar-gallery" && target.place !== "bar") {
            cancelDrag("bar gallery accepts bar drops only");
            return;
        }
        lastDragEnd = Object.assign({}, request, {
            target: target.place,
            targetOutput: target.output
        });
        const before = request.landing?.before || "";
        Qt.callLater(() => {
            if (!drag || drag.token !== request.token)
                return;
            // Check again after release: the bar may have been locked while
            // dragging. Panel-only rearrangement remains independent of it.
            if (barLocked(request, target)) {
                cancelDrag("bar movement locked");
                return;
            }
            const perMonitor = snapshot.monitorBars && (request.source === "bar" || target.place === "bar");
            if (perMonitor) {
                if (request.source === "bar" && (target.place !== "bar" || target.output !== request.output))
                    moveBarControl(request.output, request.id, "", false);
                if (target.place === "bar") {
                    if (request.source === "panel")
                        placeFromMonitor(target.output, request.id, "bar");
                    else
                        moveBarControl(target.output, request.id);
                } else if (target.place === "panel") {
                    const globalBar = Layout.inPlace(snapshot, request.id, "bar");
                    const next = Layout.enterPanel(snapshot, panelIds, request.id, before, meta(request.id));
                    next.controls[request.id].location = globalBar ? "both" : "panel";
                    save(next);
                }
            } else if (request.source === target.place && target.place !== "gallery") {
                if (target.place === "panel") {
                    const old = location(request.id);
                    const next = Layout.enterPanel(snapshot, panelIds, request.id, before, meta(request.id));
                    next.controls[request.id].location = old;
                    save(next);
                }
            } else if (target.place === "panel")
                save(Layout.enterPanel(snapshot, panelIds, request.id, before, meta(request.id)));
            else
                move(request.id, target.place);
            drag = null;
            if (target.place === "bar")
                barDrop(request.id, target.output, x);
            dragCompleted(target.place);
        });
    }
    Component.onCompleted: {
        storage.text();
        // Nothing is being edited yet: a session that ended in the middle of it left the bar unlocked.
        if (BarLayout.unlocked)
            BarLayout.setUnlocked(false);
    }
    FileView {
        id: storage
        path: Paths.controlCenterState
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: failure => {
            state.ready = failure === FileViewError.FileNotFound;
            if (state.ready)
                state.snapshot = {};
            if (!state.ready)
                state.error = Language.tr("No se pudieron cargar los controles.", "Could not load controls.");
        }
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (!Layout.valid(data))
                    throw new Error("Invalid controls");
                state.snapshot = data;
                state.ready = true;
                state.error = "";
            } catch (e) {
                state.ready = false;
                state.error = Language.tr("Configuración de controles inválida; se conservó el archivo.", "Invalid controls configuration; file preserved.");
            }
        }
        onSaveFailed: state.error = Language.tr("No se pudieron guardar los controles.", "Could not save controls.")
    }
}
