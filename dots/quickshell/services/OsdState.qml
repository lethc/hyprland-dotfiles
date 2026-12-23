pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"

// What the on-screen level shows after a key or the wheel changes the volume or the brightness,
// and the short sound of each volume step. One instance; LevelOsd draws it on `output`.
Scope {
    id: osd

    required property var desktop
    required property var sunset
    // "volume", "brightness" (the laptop's panel) or "gamma" (the filter of the bar's sun).
    property string kind: ""
    property bool shown: false
    property string output: ""
    property int brightness: 0
    readonly property bool muted: kind === "volume" && !!desktop.audioStatus?.muted
    // The volume is live, so it also follows what changes while it is on screen.
    readonly property int percentage: kind === "volume" ? desktop.audioStatus?.percentage ?? 0 : kind === "gamma" ? sunset.brightness : brightness
    readonly property string icon: kind === "volume" ? desktop.audioIcon : kind === "gamma" ? "light_mode" : "brightness_6"
    property double soundedAt: 0

    function show(what) {
        const focused = Hyprland.focusedMonitor?.name || "";
        // The keys only change the built-in panel, so its level belongs there.
        const panel = what === "brightness" ? Quickshell.screens.find(screen => /^(eDP|LVDS|DSI)/.test(screen.name)) : null;
        output = panel?.name || focused || Quickshell.screens[0]?.name || "";
        kind = what;
        shown = true;
        hide.restart();
    }
    function showVolume(sound) {
        if (!desktop.audioStatus)
            return;
        show("volume");
        if (sound)
            play();
    }
    function showBrightness(value) {
        brightness = Math.max(0, Math.min(100, value));
        show("brightness");
    }
    // At the new volume, and spaced while a key is held down.
    function play() {
        const now = Date.now();
        if (!AppearanceSettings.volumeSound || desktop.audioStatus?.muted || now - soundedAt < 90)
            return;
        soundedAt = now;
        Quickshell.execDetached(["pw-play", "--media-role", "Notification", Paths.volumeSound]);
    }

    Timer {
        id: hide
        interval: 1400
        onTriggered: osd.shown = false
    }
    Connections {
        target: osd.desktop
        function onVolumeStepped() { osd.showVolume(true); }
    }
    Connections {
        target: osd.sunset
        function onStepped() { osd.show("gamma"); }
    }
}
