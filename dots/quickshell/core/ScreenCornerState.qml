pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

// Which monitors show a window that fills the whole screen with rounded corners, from
// scripts/screen-corners.py. The gaps outside those corners at the foot of the screen get the
// bar's fade turned upside down (modules/bar/BarFadeCorner.qml). Only the Skyline bar has a
// fade, and the gaps only exist while full-screen Snap cells are edge to edge with rounded corners.
Singleton {
    id: state

    property var covered: ({})
    readonly property bool wanted: AppearanceSettings.ready && DesktopStyle.skyline && ["gradient", "glass"].includes(BarBackdropState.material)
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
