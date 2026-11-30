pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import Quickshell
import Quickshell.Io
import "NotificationSoundRules.js" as Rules

Scope {
    id: sounds

    property var customSounds: ({
            "ticktick": soundDirectory + "/tick-notification.ogg"
        })
    // LineageOS's default notification sound (AOSP, Apache-2.0); notification.mp3 is the previous one.
    property string defaultSound: soundDirectory + "/Argon.ogg"
    // Legacy script titles. Current captures use the suppress-sound protocol hint.
    property var mutedScriptTitles: ["Screenshot", "Screenshot guardada", "Extracted English Text", "Extracted Spanish Text", "Extracted Korean Text"]
    // Add application names or desktop IDs here to silence their extra chime.
    property var mutedSources: ["whatsapp", "whatsie", "whatsdesk", "zapzap"]
    // Exact system/crash-report senders; ordinary app errors remain audible.
    property var mutedSystemSources: ["Notificaciones del sistema", Language.t("Sistema de notificación de fallos"), "System Notifications", "Crash Report Handler", "The KDE Crash Handler", "org.kde.drkonqi", "drkonqi"]
    // These assets live outside Quickshell's virtual QML filesystem.
    property string soundDirectory: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/assets/sounds"

    function play(notification, quiet) {
        const path = Rules.soundFor(notification, quiet, mutedSources, customSounds, defaultSound, mutedScriptTitles, mutedSystemSources);
        // A burst should not create overlapping audio or a queue of old chimes.
        if (!path || player.running)
            return;
        player.command = ["mpv", "--no-config", "--load-scripts=no", "--no-video", "--ao=pipewire", "--audio-client-name=Quickshell notifications", "--really-quiet", "--", path];
        player.running = true;
    }
    function stop() {
        if (player.running)
            player.running = false;
    }

    Process {
        id: player

        stderr: StdioCollector {
            onStreamFinished: if (text.trim())
                console.warn("Notification audio:", text.trim())
        }

        onExited: (code, status) => {
            if (code !== 0)
                console.warn("Notification sound playback failed (exit " + code + ").");
        }
    }
}
