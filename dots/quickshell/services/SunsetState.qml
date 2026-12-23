pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Scope {
    id: sunset

    readonly property bool busy: process.running && operation !== "status"
    readonly property int brightness: state.available ? Math.round(state.gamma) : 100
    readonly property bool enabled: state.available && state.enabled
    property string error: ""
    property string operation: "status"
    property var pending: []
    property var state: ({
            available: false,
            enabled: false,
            temperature: null,
            gamma: null
        })
    readonly property string tooltip: {
        if (error)
            return error + "\nClic para reintentar.";
        const title = enabled ? "Filtro de luz azul: activado · " + state.temperature + " K" : "Filtro de luz azul: desactivado";
        const brightness = state.available ? "\nBrillo (gamma): " + Math.round(state.gamma) + "%" : "\nHyprsunset se iniciará al usar el control.";
        return title + brightness + "\nClic: activar/desactivar · Scroll: brillo ±10%";
    }

    // The brightness moved one step, from the wheel or a shortcut.
    signal stepped
    function setBrightness(value) {
        if (!Number.isFinite(value)) return;
        request("brightness", Math.max(10, Math.min(100, Math.round(value))));
    }
    function request(action, value) {
        const command = { action: action, value: value };
        if (process.running) {
            if (action !== "status") {
                // Coalesce consecutive absolute slider requests while preserving
                // the order of filter toggles and relative wheel adjustments.
                if (action === "brightness" && pending.length && pending[pending.length - 1].action === "brightness")
                    pending = pending.slice(0, -1).concat([command]);
                else
                    pending = pending.concat([command]);
            }
            return;
        }
        operation = action;
        if (action !== "status")
            error = "";
        const args = ["python3", Paths.script("sunset-control.py"), action];
        if (action === "brightness") args.push("--percent", String(value));
        process.command = args;
        process.running = true;
    }

    Component.onCompleted: request("status")

    Timer {
        interval: 5000
        repeat: true
        running: true

        onTriggered: sunset.request("status")
    }
    Process {
        id: process

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.ok) {
                        sunset.state = result;
                        if (["increase", "decrease"].includes(sunset.operation))
                            sunset.stepped();
                    } else
                        sunset.error = result.error || "No se pudo cambiar el filtro.";
                } catch (e) {
                    sunset.error = "No se pudo leer el estado de hyprsunset.";
                }
            }
        }

        onExited: (exitCode, exitStatus) => Qt.callLater(() => {
                if ((exitCode !== 0 || exitStatus !== 0) && !sunset.error)
                    sunset.error = "No se pudo ejecutar el control de hyprsunset.";
                if (sunset.pending.length) {
                    const next = sunset.pending[0];
                    sunset.pending = sunset.pending.slice(1);
                    sunset.request(next.action, next.value);
                }
            })
    }
    IpcHandler {
        function brightness(percent: int): void {
            sunset.setBrightness(percent);
        }
        function decrease(): void {
            sunset.request("decrease");
        }
        function increase(): void {
            sunset.request("increase");
        }
        function status(): string {
            return JSON.stringify(Object.assign({}, sunset.state, {
                busy: sunset.busy,
                error: sunset.error
            }));
        }
        function toggle(): void {
            sunset.request("toggle");
        }

        target: "sunset"
    }
}
