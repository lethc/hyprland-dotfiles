pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// How light is the wallpaper behind each bar (0 dark .. 1 light), by output name, from
// scripts/bar-backdrop.py. It only runs for a see-through Skyline bar, the one that has no
// material of its own to keep its text readable.
Singleton {
    id: state

    property var luminances: ({})
    readonly property bool wanted: AppearanceSettings.ready && !DesktopStyle.bottom && !DesktopStyle.kali && AppearanceSettings.barMaterial !== "standard"

    // Negative while unknown, so the bar keeps the theme's ink.
    function luminanceFor(output) {
        const value = luminances[output];
        return typeof value === "number" ? value : -1;
    }

    Process {
        id: poller
        running: state.wanted
        command: ["python3", Quickshell.shellPath("scripts/bar-backdrop.py")]
        onRunningChanged: if (!running && !state.wanted)
            state.luminances = ({})
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data && typeof data === "object" && !Array.isArray(data))
                        state.luminances = data;
                } catch (e) {}
            }
        }
    }
    // Restart the script if it ever exits while it is still wanted.
    Timer {
        interval: 3000
        running: state.wanted && !poller.running
        onTriggered: poller.running = true
    }
}
