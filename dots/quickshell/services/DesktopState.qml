pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick
import "../core"
import "AudioMixerLogic.js" as Audio
import "MetricHistory.js" as History

// Shared desktop data. Keep polling here so each monitor reuses the same values.
Scope {
    id: desktop

    // The map is shared by every user: "file://~/" stands for the home folder.
    readonly property var appIcons: JSON.parse((iconMap.text() || "{}").replaceAll("file://~/", "file://" + Quickshell.env("HOME") + "/"))
    readonly property string audioIcon: {
        if (audioStatus?.muted)
            return "volume_off";
        const percentage = audioStatus?.percentage ?? 100;
        return percentage === 0 ? "volume_mute" : percentage < 50 ? "volume_down" : "volume_up";
    }
    readonly property date controlDate: controlClock.date
    SystemClock {
        id: controlClock
        precision: SystemClock.Minutes
    }
    property var quickStatus: ({})
    function refreshQuickStatus() {
        if (!quickProbe.running)
            quickProbe.running = true;
    }
    Process {
        id: quickProbe
        command: ["python3", Paths.script("quick-settings-status.py")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    desktop.quickStatus = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 4000
        repeat: true
        running: true
        onTriggered: desktop.refreshQuickStatus()
    }
    // The default output, straight from PipeWire: it follows every change, whoever makes it, and
    // a change shows at once. {percentage, muted}, or null without an output.
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property var audioStatus: Audio.deviceStatus(audioSink)
    PwObjectTracker {
        objects: desktop.audioSink ? [desktop.audioSink] : []
    }
    property string memory: "—"
    property string cpu: "—"
    property var disk: null
    property var networkTraffic: null
    // Two minutes in memory only, shared by both monitors and all popup opens.
    property var metricHistory: ({
            cpu: [],
            ram: [],
            disk: [],
            download: [],
            upload: []
        })
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0] || null

    function appIcon(name) {
        if (Theme.usesIconMap) {
            const themed = Theme.themedIcon(name);
            return themed !== name ? themed : Quickshell.iconPath(name, "application-x-executable");
        }
        return appIcons[name] || Quickshell.iconPath(name, "application-x-executable");
    }
    // The icon of a window's application, from its Wayland app id.
    function windowIcon(appId) {
        return appIcon(DesktopEntries.heuristicLookup(appId || "")?.icon || appId || "application-x-executable");
    }
    // From the keys or the wheel, not from a slider, which already shows its level.
    signal volumeStepped
    function stepVolume(direction, limit) {
        const done = Audio.stepDevice(audioSink, direction > 0 ? 5 : -5, limit);
        if (done)
            volumeStepped();
        return done;
    }
    function setVolume(percentage) {
        if (audioSink)
            Audio.setPercentage([audioSink], percentage, true);
    }
    function toggleMute() {
        if (audioSink)
            Audio.toggleMute([audioSink], true);
    }

    FileView {
        id: iconMap

        blockLoading: true
        path: Paths.appIcons
    }
    // One sampler serves every bar: CPU and network every 2 s, disk every 30 s.
    Process {
        id: systemMetrics
        command: ["python3", "-u", Paths.script("system-metrics.py")]
        running: true
        stdout: SplitParser {
            onRead: data => {
                try {
                    const readings = JSON.parse(data);
                    desktop.cpu = typeof readings.cpu === "number" ? String(readings.cpu) : "—";
                    desktop.disk = readings.disk || null;
                    desktop.networkTraffic = readings.network || null;
                    desktop.metricHistory = {
                        cpu: History.append(desktop.metricHistory.cpu, readings.cpu),
                        ram: History.append(desktop.metricHistory.ram, desktop.memory === "—" ? null : Number(desktop.memory)),
                        disk: History.append(desktop.metricHistory.disk, readings.disk?.percentage),
                        download: History.append(desktop.metricHistory.download, readings.network?.download, 60, Infinity),
                        upload: History.append(desktop.metricHistory.upload, readings.network?.upload, 60, Infinity)
                    };
                } catch (error) {
                    desktop.cpu = "—";
                    desktop.disk = null;
                    desktop.networkTraffic = null;
                }
            }
        }
        onExited: {
            desktop.cpu = "—";
            desktop.disk = null;
            desktop.networkTraffic = null;
            metricsRestart.restart();
        }
    }
    Timer {
        id: metricsRestart
        interval: 3000
        onTriggered: systemMetrics.running = true
    }
    Process {
        id: ram

        command: ["awk", "/MemTotal:/ {t=$2} /MemAvailable:/ {a=$2} END {if(t) printf \"%.0f\", (t-a)*100/t}", "/proc/meminfo"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: desktop.memory = this.text.trim()
        }
    }
    Timer {
        interval: 5000
        repeat: true
        running: true

        onTriggered: ram.running = true
    }
}
