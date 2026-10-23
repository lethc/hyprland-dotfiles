pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Scope {
    id: vpn

    readonly property bool active: known && state.connected
    readonly property bool busy: process.running && operation !== "status"
    property string error: ""
    property bool known: false
    property string operation: "status"
    property string payload: ""
    property var presets: [
        {
            name: Language.t("Más rápido disponible"),
            mode: "fastest",
            value: ""
        }
    ]
    property var queued: null
    property int selected: 0
    property var state: ({
            connected: false,
            label: Language.t("Comprobando…"),
            server: "",
            location: "",
            signedIn: null
        })

    signal authenticationRequested

    function connect() {
        request("connect", {
            preset: presets[selected] || presets[0]
        });
    }
    function request(action, extra) {
        if (process.running) {
            if (action !== "status" && !busy)
                queued = {
                    action: action,
                    extra: extra
                };
            return;
        }
        operation = action;
        error = "";
        payload = JSON.stringify(Object.assign({
            action: action
        }, extra || {})) + "\n";
        process.running = true;
    }
    function terminal(mode) {
        Language.execDetached(["kitty", "--title", mode === "signin" ? Language.t("Inicio de sesión de Proton VPN") : "Ajustes de Proton VPN", "python3", Paths.script("vpn-control.py"), mode]);
    }

    Component.onCompleted: request("status")

    Timer {
        interval: 10000
        repeat: true
        running: true

        onTriggered: vpn.request("status")
    }
    Process {
        id: process

        command: ["python3", Paths.script("vpn-control.py")]
        stdinEnabled: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.presets)
                        vpn.presets = result.presets;
                    if (result.ok) {
                        vpn.state = result.state;
                        vpn.known = true;
                        vpn.presets = result.presets;
                        if (vpn.selected >= vpn.presets.length)
                            vpn.selected = 0;
                    } else {
                        vpn.error = result.error;
                        vpn.known = false;
                        if (result.needsAuth)
                            vpn.state = Object.assign({}, vpn.state, {
                                signedIn: false
                            });
                        if (result.needsAuth && vpn.operation === "connect") {
                            vpn.authenticationRequested();
                            vpn.terminal("signin");
                        }
                    }
                } catch (e) {
                    vpn.error = "No se pudo leer el estado de Proton VPN.";
                    vpn.known = false;
                }
            }
        }

        onExited: Qt.callLater(() => {
            if (vpn.queued) {
                const next = vpn.queued;
                vpn.queued = null;
                vpn.request(next.action, next.extra);
            }
        })
        onStarted: {
            write(vpn.payload);
            vpn.payload = "";
        }
    }
}
