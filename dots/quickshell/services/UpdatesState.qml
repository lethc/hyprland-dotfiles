pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// One checker and cache for every bar; popup visibility never starts another job.
Scope {
    id: updates
    readonly property bool busy: checker.running
    property var snapshot: ({sources: {}, checkedAt: 0})
    property string failure: ""
    readonly property var packages: Object.values(snapshot.sources || {}).reduce((items, source) => items.concat(source.updates || []), [])
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property int count: packages.length
    readonly property string error: failure || Language.t(snapshot.error || "") || Object.entries(snapshot.sources || {})
        .filter(pair => pair[1].error).map(pair => (pair[0] === "repo" ? Language.t("Repositorios") : "AUR") + ": " + Language.t(pair[1].error)).join("\n")
    readonly property bool known: !!snapshot.sources?.repo?.lastSuccess
    readonly property string barLabel: AppearanceSettings.updatesCountMode === "sources"
        ? "Arch " + countLabel("repo") + " · AUR " + countLabel("aur")
        : known ? String(count) : "—"
    function countFor(source) {
        return packages.filter(item => item.source === source).length;
    }
    function countLabel(source) {
        return snapshot.sources?.[source]?.lastSuccess ? String(countFor(source)) : "—";
    }
    function sourceTitle(source) {
        if (source === "repo") return "Arch · pacman";
        const helper = snapshot.aurHelper || (snapshot.sources?.aur?.available ? "yay" : "");
        return "AUR" + (helper ? " · " + helper : "");
    }
    function sourceEmptyText(source) {
        const data = snapshot.sources?.[source];
        if (data?.error) return Language.t("No se pudo completar la comprobación");
        if (data?.available === false) return Language.t("No disponible");
        if (!data?.lastSuccess) return Language.t("Esperando la primera comprobación");
        return Language.t("Sin actualizaciones");
    }
    readonly property string tooltip: Language.t("Actualizaciones de Arch Linux")
        + "\n" + sourceTitle("repo") + ": " + countLabel("repo")
        + "\n" + sourceTitle("aur") + ": " + countLabel("aur")
        + (busy ? "\n" + Language.t("Comprobando…") : "")
        + (error ? "\n" + error : "") + "\n" + Language.t("Clic: ver paquetes · Clic derecho: opciones")
    function refresh(force) {
        if (busy) return;
        failure = "";
        checker.command = ["python3", Paths.script("arch-updates.py")].concat(force ? ["--refresh"] : []);
        checker.running = true;
    }
    Component.onCompleted: refresh(false)
    Timer {
        interval: 60000
        repeat: true
        running: true
        // The adapter checks the network at most every 30 min; local database
        // changes invalidate the cache after packages are installed/upgraded.
        onTriggered: updates.refresh(false)
    }
    Process {
        id: checker
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.version !== 1 || !result.sources) throw new Error("format");
                    updates.snapshot = result;
                } catch (e) {
                    updates.failure = Language.t("No se pudo leer la lista de actualizaciones");
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0)
                updates.failure = Language.t("No se pudo ejecutar la comprobación");
        }
    }
    IpcHandler {
        target: "updates"
        function refresh(): void { updates.refresh(true); }
        function status(): string {
            return JSON.stringify({busy: updates.busy, count: updates.count, known: updates.known,
                error: updates.error, packages: updates.packages, snapshot: updates.snapshot});
        }
    }
}
