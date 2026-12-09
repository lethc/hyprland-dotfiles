pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Bluetooth as the bar needs it: the adapter, the paired devices and, for audio devices, whether
// their sound really works (the link is only LE, there is no audio card, the profile is off or the
// sound goes to another output). scripts/bluetooth-control.py reads and repairs all of it.
Scope {
    id: bluetooth

    property bool available: false
    readonly property bool busy: process.running && operation !== "status"
    property var devices: []
    property string operation: "status"
    property string operationMac: ""
    property bool powered: false
    property int problems: 0
    property var result: null
    // unavailable | off | idle | connected | problem
    property string summary: "unavailable"
    property var queued: null

    function repair(mac) {
        request(["repair", mac]);
    }
    function connectDevice(mac) {
        request(["connect", mac]);
    }
    function disconnectDevice(mac) {
        request(["disconnect", mac]);
    }
    function setPowered(on) {
        request(["power", on ? "on" : "off"]);
    }
    function refresh() {
        request(["status"]);
    }
    function request(args) {
        const action = args[0];
        if (process.running) {
            if (action !== "status" && !busy)
                queued = args;
            return;
        }
        operation = action;
        operationMac = args[1] && action !== "power" ? args[1] : "";
        if (action !== "status")
            result = null;
        process.command = ["python3", Paths.script("bluetooth-control.py")].concat(args);
        process.running = true;
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 8000
        repeat: true
        running: true

        onTriggered: bluetooth.refresh()
    }
    Process {
        id: process

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const report = JSON.parse(text);
                    if (!report.ok)
                        return;
                    bluetooth.available = report.available;
                    bluetooth.powered = report.powered;
                    bluetooth.summary = report.summary;
                    bluetooth.problems = report.problems;
                    bluetooth.devices = report.devices;
                    if (report.result)
                        bluetooth.result = Object.assign({
                            action: bluetooth.operation,
                            mac: bluetooth.operationMac
                        }, report.result);
                } catch (e) {
                    if (bluetooth.operation !== "status")
                        bluetooth.result = {
                            action: bluetooth.operation,
                            mac: bluetooth.operationMac,
                            ok: false,
                            reason: "script"
                        };
                }
            }
        }

        onExited: Qt.callLater(() => {
            if (bluetooth.queued) {
                const next = bluetooth.queued;
                bluetooth.queued = null;
                bluetooth.request(next);
            }
        })
    }
}
