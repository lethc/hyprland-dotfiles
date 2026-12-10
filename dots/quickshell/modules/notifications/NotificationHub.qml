pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import "NotificationGrouping.js" as Grouping
import "NotificationIcons.js" as Icons
import "../../core"

Scope {
    id: hub

    property var deadlines: ({})
    property var toastTimes: ({})
    property real now: Date.now()
    function receivedAt(n) {
        return records.find(record => record.key === liveKeys[n.id])?.timestamp || toastTimes[n.id] || 0;
    }
    Timer { interval: 30000; repeat: true; running: true; onTriggered: hub.now = Date.now() }
    property string error: ""
    readonly property var groups: Grouping.groupHistory(history)
    readonly property var history: records.map(record => {
        const live = notifications.find(n => liveKeys[n.id] === record.key);
        return Object.assign({}, record, {
            appIcon: live && Icons.imageIsIcon(live) && live.image ? live.image : record.appIcon,
            image: live ? (Icons.imageIsIcon(live) ? "" : live.image) : record.image,
            actions: live ? live.actions : []
        });
    })
    readonly property int historyLimit: 100
    // Only this process owns these associations; D-Bus IDs can repeat after reboot.
    property var liveKeys: ({})
    property bool loadFinished: false
    readonly property var notifications: server.trackedNotifications.values.slice().reverse()
    property bool quiet: false
    // The date panel's last tab, "notifications" or "calendar". Kept here so
    // that it holds after closing and is the same on every monitor.
    property string dateTab: "notifications"
    readonly property bool silenced: quiet || PresentationMode.active
    property bool ready: false
    property var records: []
    property int serial: 0
    property var toastIds: []
    readonly property var toasts: notifications.filter(n => toastIds.includes(n.id)).slice(0, 3)

    function clear() {
        historyFile.text();
        const live = notifications.filter(n => !n.transient);
        records = [];
        save();
        live.forEach(n => n.dismiss());
    }
    function closed(id) {
        const key = liveKeys[id];
        const keys = Object.assign({}, liveKeys);
        delete keys[id];
        liveKeys = keys;
        const times = Object.assign({}, toastTimes);
        delete times[id];
        toastTimes = times;
        hideToast(id);
        if (key) {
            records = records.filter(r => r.key !== key);
            save();
        }
    }
    function dismissGroup(items) {
        const keys = items.map(record => record.key);
        const live = notifications.filter(n => keys.includes(liveKeys[n.id]));
        records = records.filter(r => !keys.includes(r.key));
        save();
        live.forEach(n => n.dismiss());
    }
    function dismissRecord(record) {
        const live = notifications.find(n => liveKeys[n.id] === record.key);
        records = records.filter(r => r.key !== record.key);
        save();
        if (live)
            live.dismiss();
    }
    function hideToast(id) {
        toastIds = toastIds.filter(value => value !== id);
    }
    function remember(n) {
        historyFile.text(); // Finish startup loading before the first mutation.
        const keys = Object.assign({}, liveKeys);
        let key = keys[n.id];
        if (n.transient) {
            if (key) {
                records = records.filter(r => r.key !== key);
                delete keys[n.id];
                liveKeys = keys;
                save();
            }
            return;
        }
        // Only lastGeneration permits reattaching a saved D-Bus identity.
        if (!key && n.lastGeneration) {
            const old = records.find(r => r.liveId === n.id && r.appName === n.appName && r.summary === n.summary && r.body === n.body);
            if (old)
                key = old.key;
        }
        const previous = records.find(r => r.key === key);
        if (!key)
            key = Date.now().toString(36) + "-" + (++serial) + "-" + n.id;
        keys[n.id] = key;
        liveKeys = keys;
        const record = {
            key: key,
            liveId: n.id,
            appName: n.appName,
            desktopEntry: n.desktopEntry || "",
            summary: n.summary,
            body: n.body,
            appIcon: Icons.iconName(n),
            image: Icons.imageIsIcon(n) ? "" : savedImage(n.image),
            timestamp: previous ? previous.timestamp : Date.now()
        };
        const next = previous ? records.map(r => r.key === key ? record : r) : [record].concat(records);
        const evicted = next.slice(historyLimit);
        records = next.slice(0, historyLimit);
        save();
        evicted.forEach(r => {
            const live = notifications.find(item => liveKeys[item.id] === r.key);
            if (live)
                live.dismiss();
        });
    }
    function save() {
        if (ready)
            historyFile.setText(JSON.stringify({
                version: 1,
                notifications: records
            }, null, 2));
    }
    function savedImage(value) {
        // image:// notification providers belong to the old process. Keep only
        // filesystem paths; missing files simply collapse in NotificationCard.
        return typeof value === "string" && (value.startsWith("/") || value.startsWith("file://")) ? value : "";
    }

    Component.onCompleted: historyFile.text()
    onSilencedChanged: if (silenced) {
        toastIds = [];
        notificationSounds.stop();
    }

    NotificationSounds {
        id: notificationSounds
    }
    FileView {
        id: historyFile

        atomicWrites: true
        blockLoading: true
        // The bounded history is committed before a restart can interrupt a write.
        blockWrites: true
        path: Paths.notificationHistory

        onLoadFailed: failure => {
            hub.loadFinished = true;
            hub.ready = failure === FileViewError.FileNotFound;
            if (!hub.ready) {
                hub.error = Language.t("No se pudo cargar el historial; se conservó el archivo existente.");
                console.warn(hub.error);
            }
        }
        onLoaded: {
            if (hub.loadFinished)
                return;
            try {
                const data = JSON.parse(text());
                if (data.version !== 1 || !Array.isArray(data.notifications))
                    throw new Error("Unsupported history format");
                const seen = {};
                hub.records = data.notifications.filter(r => {
                    if (!r || typeof r.key !== "string" || seen[r.key] || r.transient || typeof r.appName !== "string" || typeof r.summary !== "string" || typeof r.body !== "string" || !Number.isFinite(r.timestamp))
                        return false;
                    seen[r.key] = true;
                    return true;
                }).slice(0, hub.historyLimit).map(r => ({
                            key: r.key,
                            appName: r.appName,
                            summary: r.summary,
                            body: r.body,
                            desktopEntry: typeof r.desktopEntry === "string" ? r.desktopEntry : "",
                            appIcon: typeof r.appIcon === "string" ? r.appIcon : "",
                            image: hub.savedImage(r.image),
                            timestamp: r.timestamp,
                            liveId: Number.isInteger(r.liveId) ? r.liveId : -1
                        }));
                hub.ready = true;
            } catch (e) {
                hub.error = Language.t("No se pudo leer el historial; se conservó el archivo existente: ") + e;
                console.warn(hub.error);
            }
            hub.loadFinished = true;
        }
        onSaveFailed: {
            hub.error = "No se pudo guardar el historial de notificaciones.";
            console.warn(hub.error);
        }
        onSaved: hub.error = ""
    }
    NotificationServer {
        id: server

        actionsSupported: true
        bodyMarkupSupported: false
        bodySupported: true
        imageSupported: true
        keepOnReload: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            hub.remember(n);
            hub.toastTimes = Object.assign({}, hub.toastTimes, {[n.id]: hub.receivedAt(n) || Date.now()});
            n.closed.connect(() => hub.closed(n.id));
            // Replacements update the existing card and saved record in place.
            const refresh = () => hub.remember(n);
            n.summaryChanged.connect(refresh);
            n.bodyChanged.connect(refresh);
            n.appNameChanged.connect(refresh);
            n.desktopEntryChanged.connect(refresh);
            n.appIconChanged.connect(refresh);
            n.imageChanged.connect(refresh);
            n.transientChanged.connect(refresh);
            if (n.lastGeneration)
                return;
            notificationSounds.play(n, hub.silenced);
            const now = Date.now();
            const persistent = n.expireTimeout === 0 || n.urgency === NotificationUrgency.Critical;
            // Quickshell 0.3.2 exposes the raw D-Bus timeout in milliseconds.
            const durationMs = n.expireTimeout > 0 ? n.expireTimeout : 7000;
            const maxToastMs = 12000;
            // Opt-in hint for reminders that must stay on screen until acted on.
            const sticky = (n.hints || {})["x-quickshell-sticky"] === true;
            const times = Object.assign({}, hub.deadlines);
            // Limit the floating card independently of the notification's lifetime.
            times[n.id] = {
                toast: sticky ? Number.POSITIVE_INFINITY : now + (persistent ? maxToastMs : Math.min(durationMs, maxToastMs)),
                transient: n.transient && !persistent ? now + durationMs : 0
            };
            hub.deadlines = times;
            hub.toastIds = hub.toastIds.filter(id => id !== n.id);
            if (!hub.silenced)
                hub.toastIds = hub.toastIds.concat([n.id]);
            if (server.trackedNotifications.values.length > 100)
                server.trackedNotifications.values[0].dismiss();
        }
    }
    Timer {
        interval: 500
        repeat: true
        running: Object.keys(hub.deadlines).length > 0

        onTriggered: {
            const now = Date.now();
            const times = {};
            const expired = [];
            hub.notifications.forEach(n => {
                const deadline = hub.deadlines[n.id];
                if (!deadline)
                    return;
                const toast = deadline.toast > now ? deadline.toast : 0;
                const transient = deadline.transient > now ? deadline.transient : 0;
                if (toast || transient)
                    times[n.id] = {toast, transient};
                if (n.transient && deadline.transient && !transient)
                    expired.push(n);
            });
            hub.toastIds = hub.toastIds.filter(id => times[id]?.toast);
            hub.deadlines = times;
            expired.forEach(n => n.expire());
        }
    }
}
