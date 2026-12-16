pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "BarInk.js" as Ink

// What is behind each bar: the strip of wallpaper under it, by output name, from
// scripts/bar-backdrop.py ({mean, low, high} luminances, see core/BarInk.js). It tells a
// see-through Skyline bar, which has no material of its own to keep its text readable, whether
// to turn its ink over or to veil itself, and whether "Transparent without blur" is allowed.
Singleton {
    id: state

    property var strips: ({})
    readonly property bool wanted: AppearanceSettings.ready && !DesktopStyle.bottom && !DesktopStyle.kali

    // Null while unknown, so the bar keeps the theme's ink and the chosen material.
    function stripFor(output) {
        const strip = strips[output];
        return Ink.known(strip) ? strip : null;
    }

    // "Transparent without blur" gives the text nothing to stand on, so it is refused while the
    // wallpaper behind any bar would need a scrim to be read (the blur rule is shared by every
    // bar). The choice is kept: it comes back as soon as the wallpaper allows it.
    readonly property bool clearBlocked: wanted && Object.keys(strips).some(output => Ink.plan(stripFor(output), Theme.background, "clear", Theme.text).scrim > 0)
    // The material the bars actually show.
    readonly property string material: AppearanceSettings.barMaterial === "clear" && clearBlocked ? "transparent" : AppearanceSettings.barMaterial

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
