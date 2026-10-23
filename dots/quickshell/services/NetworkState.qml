pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

Scope {
    id: network

    property var status: ({
            icon: "help_outline",
            connected: false,
            kind: "unknown"
        })

    Process {
        id: probe

        command: ["python3", Paths.script("network-status.py")]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    network.status = JSON.parse(text);
                } catch (e) {
                    network.status = {
                        icon: "help_outline",
                        connected: false,
                        kind: "unknown"
                    };
                }
            }
        }
    }
    Timer {
        interval: 3000
        repeat: true
        running: true

        onTriggered: if (!probe.running)
            probe.running = true
    }
}
