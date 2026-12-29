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
    // BrightnessState: the light of each screen.
    property var light: null
    // "volume", "brightness" (the light of a screen) or "gamma" (the image, where the light cannot change).
    property string kind: ""
    property bool shown: false
    property string output: ""
    property int brightness: 0
    readonly property bool muted: kind === "volume" && !!desktop.audioStatus?.muted
    // The volume is live, so it also follows what changes while it is on screen.
    readonly property int percentage: kind === "volume" ? desktop.audioStatus?.percentage ?? 0 : kind === "gamma" ? sunset.brightness : brightness
    readonly property string icon: kind === "volume" ? desktop.audioIcon : kind === "gamma" ? "light_mode" : "brightness_6"
    property double soundedAt: 0

    function show(what, name) {
        const focused = Hyprland.focusedMonitor?.name || "";
        // The keys only change the built-in panel, so their level belongs there.
        const panel = what === "brightness" ? Quickshell.screens.find(screen => /^(eDP|LVDS|DSI)/.test(screen.name)) : null;
        output = name || panel?.name || focused || Quickshell.screens[0]?.name || "";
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
    // On the screen `name`, or on the laptop's.
    function showBrightness(value, name) {
        brightness = Math.max(0, Math.min(100, value));
        show("brightness", name);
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
        target: osd.light
        function onStepped(name) { osd.showBrightness(osd.light.level(name), name); }
    }
    Connections {
        target: osd.sunset
        function onStepped() { osd.show("gamma"); }
    }
}
