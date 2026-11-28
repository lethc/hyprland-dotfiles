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
    // While an upgrade runs the bar tile shows its progress instead of the counters.
    readonly property string barIcon: upgrading ? (passwordRequested ? "lock" : "downloading")
        : busy ? "hourglass_empty" : error ? "warning" : "deployed_code_update"
    readonly property string barLabel: upgrading
        ? (passwordRequested ? Language.tr("Esperando contraseña…", "Waiting for password…") : upgradeLabel)
        : AppearanceSettings.updatesCountMode === "sources"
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
        + (upgrading ? "\n" + upgradeLabel : busy ? "\n" + Language.t("Comprobando…") : "")
        + (error ? "\n" + error : "") + "\n" + Language.t("Clic: ver paquetes · Clic derecho: opciones")
    // System upgrade (scripts/arch-upgrade.py). The password only travels
    // from the prompt to the runner's stdin; nothing here stores or logs it.
    readonly property bool upgrading: upgrader.running
    property string upgradePhase: ""
    property bool passwordRequested: false
    property bool passwordRetry: false
    property var upgradeResult: null
    property bool upgradeFinished: false
    // What the progress view shows: the stage the runner reported and the
    // last lines of pacman/yay output (the full output is in last-upgrade.log).
    property var upgradeStatus: ({})
    property var upgradeLog: []
    property string upgradeTool: ""
    // The last phase that started; unlike upgradePhase it survives the end of the run.
    property string upgradeReached: ""
    property var upgradeStartedAt: null
    property var upgradeEndedAt: null
    readonly property int logLimit: 400
    readonly property string upgradeStageLabel: {
        const status = upgradeStatus;
        if (passwordRequested) return Language.tr("Esperando la contraseña de sudo", "Waiting for the sudo password");
        if (!upgrading) return "";
        switch (status.stage) {
        case "sync": return Language.tr("Sincronizando las bases de datos", "Synchronizing the package databases");
        case "search": return Language.tr("Buscando actualizaciones en AUR", "Searching the AUR for updates");
        case "resolve": return Language.tr("Resolviendo dependencias", "Resolving dependencies");
        case "download": return Language.tr("Descargando paquetes", "Downloading packages");
        case "check": return Language.tr("Comprobando los paquetes", "Checking the packages");
        case "build": return Language.tr("Compilando", "Building") + " " + (status.package || "");
        case "install": return ({installing: Language.tr("Instalando", "Installing"), upgrading: Language.tr("Actualizando", "Upgrading"),
            reinstalling: Language.tr("Reinstalando", "Reinstalling"), downgrading: Language.tr("Revirtiendo", "Downgrading"),
            removing: Language.tr("Eliminando", "Removing")})[status.action] || Language.tr("Instalando paquetes", "Installing packages");
        case "hooks": return Language.tr("Ejecutando tareas posteriores", "Running post-install hooks");
        default: return Language.tr("Preparando…", "Preparing…");
        }
    }
    readonly property string upgradeLabel: !upgrading ? ""
        : upgradePhase === "aur" ? Language.tr("Actualizando AUR…", "Updating the AUR…")
        : Language.tr("Actualizando Arch…", "Updating Arch…")
    function upgrade(simulate) {
        if (upgrading) return;
        upgradePhase = "";
        upgradeResult = null;
        upgradeFinished = false;
        passwordRetry = false;
        upgradeStatus = {};
        upgradeLog = [];
        upgradeTool = "";
        upgradeReached = "";
        upgradeStartedAt = new Date();
        upgradeEndedAt = null;
        upgrader.command = ["python3", Paths.script("arch-upgrade.py"), "run", "--lang", Language.english ? "en" : "es"]
            .concat(simulate ? ["--simulate", simulate] : []);
        upgrader.running = true;
    }
    function submitPassword(password) {
        if (!passwordRequested || !upgrading) return;
        passwordRequested = false;
        upgrader.write(JSON.stringify({password: password}) + "\n");
    }
    function cancelPassword() {
        if (!passwordRequested) return;
        passwordRequested = false;
        if (upgrading) upgrader.write(JSON.stringify({cancel: true}) + "\n");
    }
    function handleUpgradeEvent(line) {
        let event;
        try { event = JSON.parse(line); } catch (e) { return; }
        if (event.event === "phase") { upgradePhase = event.phase; upgradeReached = event.phase; upgradeTool = event.tool || ""; upgradeStatus = {}; }
        else if (event.event === "status") upgradeStatus = event;
        else if (event.event === "lines") upgradeLog = upgradeLog.concat(event.lines || []).slice(-logLimit);
        else if (event.event === "password") { passwordRetry = !!event.retry; passwordRequested = true; }
        else if (event.event === "password-closed") passwordRequested = false;
        else if (event.event === "done") { upgradeResult = event; upgradeFinished = true; upgradeEndedAt = new Date(); }
    }
    function refresh(force) {
        if (busy || upgrading) return;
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
    Process {
        id: upgrader
        stdinEnabled: true
        stdout: SplitParser { onRead: line => updates.handleUpgradeEvent(line) }
        onExited: (code, status) => {
            updates.passwordRequested = false;
            updates.upgradePhase = "";
            if (!updates.upgradeEndedAt) updates.upgradeEndedAt = new Date();
            // The runner notifies the result itself; only a crash is left to report.
            if (!updates.upgradeFinished)
                crashNotice.running = true;
            Qt.callLater(() => updates.refresh(true));
        }
    }
    Process {
        id: crashNotice
        command: ["notify-send", "-a", "Arch Linux", "-i", "dialog-error", "-u", "critical",
            Language.tr("No se pudieron completar las actualizaciones", "The updates could not be completed"),
            Language.tr("El proceso de actualización se cerró de forma inesperada. Revisa ~/.cache/quickshell/arch-updates/last-upgrade.log.",
                "The update process closed unexpectedly. Check ~/.cache/quickshell/arch-updates/last-upgrade.log.")]
    }
    signal showRequested
    IpcHandler {
        target: "updates"
        function open(): void { updates.showRequested(); }
        function refresh(): void { updates.refresh(true); }
        function upgrade(): void { updates.upgrade(""); }
        // Canned pacman/yay output, no system changes; the simulated sudo accepts "prueba".
        function simulate(scenario: string): void { updates.upgrade(scenario || "ok"); }
        function status(): string {
            return JSON.stringify({busy: updates.busy, upgrading: updates.upgrading, phase: updates.upgradePhase,
                stage: updates.upgradeStatus, stageLabel: updates.upgradeStageLabel, logLines: updates.upgradeLog.length,
                passwordRequested: updates.passwordRequested, result: updates.upgradeResult,
                count: updates.count, known: updates.known,
                error: updates.error, packages: updates.packages, snapshot: updates.snapshot});
        }
    }
}
