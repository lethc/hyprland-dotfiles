pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// Which monitors show a window that fills the whole screen with rounded corners, from
// scripts/screen-corners.py. The bar fills the wallpaper gaps outside those corners with its own
// material (modules/bar/ScreenCorners.qml). Only a top bar with material (not the i3 bar nor the
// bottom-bar styles) has one, and the gaps only exist while full-screen Snap cells are edge to
// edge with rounded corners.
Singleton {
    id: state

    property var covered: ({})
    readonly property bool wanted: AppearanceSettings.ready && !DesktopStyle.bottom && !DesktopStyle.i3
        && AppearanceSettings.snapFlush && AppearanceSettings.snapFullCorners === "rounded"

    function coveredFor(output) {
        return wanted && covered[output] === true;
    }

    Process {
        id: poller
        running: state.wanted
        command: ["python3", Quickshell.shellPath("scripts/screen-corners.py")]
        onRunningChanged: if (!running && !state.wanted)
            state.covered = ({})
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data && typeof data === "object" && !Array.isArray(data))
                        state.covered = data;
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
