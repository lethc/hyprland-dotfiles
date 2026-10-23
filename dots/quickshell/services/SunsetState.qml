pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Scope {
    id: sunset

    readonly property bool busy: process.running && operation !== "status"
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

    function request(action) {
        if (process.running) {
            if (action !== "status")
                pending = pending.concat([action]);
            return;
        }
        operation = action;
        if (action !== "status")
            error = "";
        process.command = ["python3", Paths.script("sunset-control.py"), action];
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
                    if (result.ok)
                        sunset.state = result;
                    else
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
                    sunset.request(next);
                }
            })
    }
    IpcHandler {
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
