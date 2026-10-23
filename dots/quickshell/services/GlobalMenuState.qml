pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"

// One registrar/bridge for the desktop. Never launch one per monitor.
Scope {
    id: menus
    readonly property var active: Hyprland.activeToplevel
    readonly property string address: active ? (active.address.startsWith("0x") ? active.address : "0x" + active.address) : ""
    readonly property int pid: Number(active?.lastIpcObject?.pid || 0)
    readonly property var items: snapshot.address === address && snapshot.pid === pid ? snapshot.items || [] : []
    property var snapshot: ({
            ready: false,
            items: [],
            token: 0
        })
    readonly property int token: snapshot.token || 0
    readonly property bool available: items.length > 0

    function focus() {
        if (bridge.running)
            bridge.write(JSON.stringify({
                action: "focus",
                address: address,
                pid: pid
            }) + "\n");
    }
    function request(action, id) {
        if (bridge.running && available)
            bridge.write(JSON.stringify({
                action: action,
                id: id,
                token: token,
                address: address
            }) + "\n");
    }

    onAddressChanged: {
        // New toplevels may be focused before their client JSON arrives.
        Hyprland.refreshToplevels();
        focus();
    }
    onPidChanged: focus()

    Process {
        id: bridge
        command: ["python", "-u", Paths.script("global-menu.py")]
        running: true
        stdinEnabled: true
        onStarted: menus.focus()
        onExited: {
            menus.snapshot = {
                ready: false,
                items: [],
                token: 0,
                error: Language.t("El puente de menús se detuvo.")
            };
            retry.restart();
        }
        stdout: SplitParser {
            onRead: data => {
                try {
                    menus.snapshot = JSON.parse(data);
                } catch (error) {
                    console.warn(Language.t("Global menu: respuesta inválida"), error);
                }
            }
        }
    }
    Timer {
        id: retry
        interval: 3000
        onTriggered: bridge.running = true
    }
    IpcHandler {
        target: "globalmenu"
        function status(): string {
            return JSON.stringify({
                ready: menus.snapshot.ready,
                registrar: menus.snapshot.registrar,
                address: menus.address,
                pid: menus.pid,
                available: menus.available,
                backend: menus.snapshot.backend || "",
                menus: menus.items.map(item => item.label),
                error: menus.snapshot.error || ""
            });
        }
    }
}
