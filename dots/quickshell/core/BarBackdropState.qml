pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "BarInk.js" as Ink

// What is behind each bar: the strip of wallpaper under it, by output name, from
// scripts/bar-backdrop.py ({mean, low, high} luminances, see core/BarInk.js, and the image or
// colour itself). It tells a
// Skyline bar, whose fade is thin, whether to turn its ink over or to darken the fade, and
// whether "No effect" (no bar material at all) is allowed.
Singleton {
    id: state

    property var strips: ({})
    readonly property bool wanted: AppearanceSettings.ready && !DesktopStyle.bottom && !DesktopStyle.kali

    // Null while unknown, so the bar keeps the theme's ink and the chosen material.
    function stripFor(output) {
        const strip = strips[output];
        return Ink.known(strip) ? strip : null;
    }

    // "No effect" gives the text nothing to stand on, so it is refused while the wallpaper behind
    // any bar would need a scrim to be read. The choice is kept: it comes back as soon as the
    // wallpaper allows it.
    readonly property bool noneBlocked: wanted && Object.keys(strips).some(output => Ink.planFor(stripFor(output), Theme.background, "none", Theme.text).scrim > 0)
    // The material the bars actually show.
    readonly property string material: AppearanceSettings.barMaterial === "none" && noneBlocked ? "gradient" : AppearanceSettings.barMaterial

    Process {
        id: poller
        running: state.wanted
        command: ["python3", Quickshell.shellPath("scripts/bar-backdrop.py")]
        onRunningChanged: if (!running && !state.wanted)
            state.strips = ({})
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line);
                    if (data && typeof data === "object" && !Array.isArray(data))
                        state.strips = data;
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
