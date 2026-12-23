pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import "../core"
import "MetricHistory.js" as History

// Shared desktop data. Keep polling here so each monitor reuses the same values.
Scope {
    id: desktop

    readonly property var appIcons: JSON.parse(iconMap.text() || "{}")
    readonly property string audioIcon: {
        const status = audioStatus;
        if (!status)
            return "volume_up";
        const icons = {
            mute: "volume_off",
            headphone: "headphones",
            "hands-free": "headset_mic",
            headset: "headset_mic",
            phone: "call",
            portable: "call",
            car: "directions_car"
        };
        return icons[status.alt] || (Number(status.percentage) === 0 ? "volume_mute" : Number(status.percentage) < 50 ? "volume_down" : "volume_up");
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
    property var audioStatus: null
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
    function audioCommand(args) {
        Language.execDetached(["python3", Paths.script("audio-command.py")].concat(args));
    }

    FileView {
        id: iconMap

        blockLoading: true
        path: Paths.appIcons
    }
    // Display exactly the percentage returned by the same command as Waybar.
    Process {
        id: volumeStatus

        command: ["python3", Paths.script("audio-command.py"), "status"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const status = JSON.parse(this.text);
                    desktop.audioStatus = status.percentage !== undefined ? status : null;
                } catch (error) {
                    desktop.audioStatus = null;
                }
            }
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: true

        onTriggered: {
            if (!volumeStatus.running)
                volumeStatus.running = true;
        }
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
