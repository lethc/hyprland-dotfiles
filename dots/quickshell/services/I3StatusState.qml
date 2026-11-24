pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// One shared i3status-style poller for every i3 bar. It only runs while the
// i3 desktop style is active; modules and labels live in config/i3-status.json.
Singleton {
    id: state

    property var blocks: []

    Process {
        id: poller
        running: DesktopStyle.i3
        command: ["python3", Quickshell.shellPath("scripts/i3_status.py")]
        onRunningChanged: if (!running && !DesktopStyle.i3)
            state.blocks = []
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (Array.isArray(data))
                        state.blocks = data;
                } catch (e) {}
            }
        }
    }
    // Restart the poller if it ever exits while i3 is still selected.
    Timer {
        interval: 3000
        running: DesktopStyle.i3 && !poller.running
        onTriggered: poller.running = true
    }
}
