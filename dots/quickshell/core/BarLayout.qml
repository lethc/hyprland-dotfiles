pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "BarOrder.js" as Order

Scope {
    id: preferences
    property var snapshot: ({})
    property var previews: ({})
    property var previewOutputs: []
    readonly property bool previewRequested: previewOutputs.length > 0

    function requestPreviews(output, requested) {
        const present = previewOutputs.includes(output);
        if (requested !== present)
            previewOutputs = requested ? previewOutputs.concat(output) : previewOutputs.filter(name => name !== output);
    }
    function publishPreview(output, side, items) {
        if (JSON.stringify(previews[output]?.[side]) === JSON.stringify(items))
            return;
        previews = Object.assign({}, previews, {
            [output]: Object.assign({}, previews[output], {
                [side]: items
            })
        });
    }
    function removePreview(output) {
        const next = Object.assign({}, previews);
        delete next[output];
        previews = next;
    }
    property bool ready: false
    property string error: ""
    readonly property bool unlocked: ready && snapshot.unlocked === true

    function arrange(keys, side = "right", output = "") {
        const field = side === "left" ? "leftOrder" : "order";
        return Order.arrange(Order.outputOrder(snapshot, output, side) || snapshot[field] || [], keys);
    }
    function arrangeOutput(keys, side, output) {
        const saved = Order.outputOrder(snapshot, output, side);
        return saved ? Order.arrange(saved, keys) : keys;
    }
    function resetMonitor(output) {
        if (!snapshot.monitorOrders?.[output])
            return;
        const monitorOrders = Object.assign({}, snapshot.monitorOrders);
        delete monitorOrders[output];
        update({
            monitorOrders
        });
    }
    function update(patch) {
        if (!ready)
            return;
        error = "";
        snapshot = Object.assign({}, snapshot, patch, {
            version: 1
        });
        storage.setText(JSON.stringify(snapshot, null, 2) + "\n");
    }
    function setUnlocked(value) {
        update({
            unlocked: !!value
        });
    }
    function move(key, before, keys, side = "right", output = "") {
        if (!unlocked)
            return;
        if (output) {
            update({
                monitorOrders: Order.moveOutput(snapshot, output, side, keys, key, before)
            });
            return;
        }
        const field = side === "left" ? "leftOrder" : "order";
        const order = Order.move(snapshot[field] || [], keys, key, before);
        if (JSON.stringify(order) !== JSON.stringify(snapshot[field] || [])) {
            const patch = {};
            patch[field] = order;
            update(patch);
        }
    }
    function resetOrder() {
        update({
            order: [],
            leftOrder: []
        });
    }
    Component.onCompleted: storage.text()
    FileView {
        id: storage
        path: Paths.barLayoutState
        blockLoading: true
        watchChanges: true
        atomicWrites:true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: failure => {
            preferences.ready = failure === FileViewError.FileNotFound;
            if (!preferences.ready)
                preferences.error = "No se pudo cargar el orden de la barra.";
        }
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (!value || typeof value !== "object" || Array.isArray(value) || ["order", "leftOrder"].some(field => value[field] !== undefined && (!Array.isArray(value[field]) || !value[field].every(key => typeof key === "string"))))
                    throw new Error(Language.t("Preferencias inválidas"));
                if (!Order.validMonitors(value.monitorOrders))
                    throw new Error("Invalid monitor orders");
                preferences.snapshot = value;
                preferences.ready = true;
                preferences.error = "";
            } catch (e) {
                preferences.ready = false;
                preferences.error = "No se pudo leer el orden guardado de la barra.";
            }
        }
        onSaveFailed: preferences.error = "No se pudo guardar el orden de la barra."
    }
}
