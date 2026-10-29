import QtQuick
import QtTest
import "../../modules/notifications/NotificationSoundRules.js" as Rules

TestCase {
    name: "NotificationSounds"
    function sound(notification) {
        return Rules.soundFor(notification, false, ["whatsapp"], {ticktick: "tick.ogg"}, "default.mp3", ["Screenshot"], []);
    }
    function test_capture_hint_does_not_depend_on_translated_title() {
        for (const title of ["Captura de pantalla", "Screenshot saved", "Texto en coreano extraído", "Spanish text extracted"])
            compare(sound({appName: "notify-send", summary: title, hints: {"suppress-sound": true}}), "");
    }
    function test_ordinary_notifications_and_custom_app_sounds_remain_audible() {
        compare(sound({appName: "notify-send", summary: "Time"}), "default.mp3");
        compare(sound({appName: "TickTick", summary: "Reminder"}), "tick.ogg");
        compare(sound({appName: "Screenshot editor", summary: "Other event"}), "default.mp3");
        compare(sound({appName: "WhatsApp", summary: "Message"}), "");
    }
    function test_false_hint_does_not_silence_ordinary_notification() {
        compare(sound({appName: "notify-send", summary: "Time", hints: {"suppress-sound": false}}), "default.mp3");
    }
}
