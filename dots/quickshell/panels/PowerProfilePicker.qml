pragma ComponentBehavior: Bound
import Quickshell.Io
import QtQuick
import "../core"
import "../widgets"

Column {
    id: picker
    required property bool observing
    property var snapshot: null
    property bool changeFailed: false
    readonly property var profiles: snapshot?.profiles ?? []
    readonly property var labels: ({
        "power-saver": Language.tr("Ahorro", "Power saver"),
        "balanced": Language.tr("Equilibrado", "Balanced"),
        "performance": Language.tr("Rendimiento", "Performance")
    })
    readonly property string statusMessage: {
        if (!snapshot)
            return Language.tr("Consultando perfiles…", "Checking profiles…");
        if (snapshot.error === "unavailable")
            return Language.tr("Instala power-profiles-daemon para cambiar de perfil.",
                               "Install power-profiles-daemon to switch profiles.");
        if (snapshot.error === "read-failed")
            return Language.tr("No se pudieron consultar los perfiles.", "Could not read the profiles.");
        if (changeFailed)
            return Language.tr("No se pudo cambiar el perfil de energía.", "Could not switch the power profile.");
        if (!profiles.length)
            return Language.tr("El sistema no ofrece perfiles de energía.", "The system offers no power profiles.");
        return "";
    }

    spacing: 8

    function request(profile: string): void {
        if (probe.running)
            return;
        const command = ["python3", Paths.script("power-profiles.py")];
        if (profile)
            command.push(profile);
        probe.command = command;
        probe.running = true;
    }

    onObservingChanged: if (observing) changeFailed = false

    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    picker.snapshot = JSON.parse(text);
                } catch (_) {
                    picker.snapshot = {error: "read-failed"};
                }
                if (probe.command.length === 3)
                    picker.changeFailed = picker.snapshot.error === "change-failed";
            }
        }
    }

    Timer {
        interval: 0
        running: picker.observing
        onTriggered: picker.request("")
    }

    Text {
        text: Language.tr("Perfil de energía", "Power profile")
        color: Theme.text
        font.family: "Google Sans Flex"; font.pixelSize: 13; font.bold: true
    }

    Row {
        id: choices
        width: picker.width
        visible: picker.profiles.length > 0
        spacing: 6
        Repeater {
            model: picker.profiles
            ChoiceChip {
                required property string modelData
                width: (choices.width - (picker.profiles.length - 1) * choices.spacing) / picker.profiles.length
                text: picker.labels[modelData]
                chosen: picker.snapshot?.active === modelData
                enabled: !probe.running
                Accessible.role: Accessible.RadioButton
                Accessible.checkable: true
                Accessible.checked: chosen
                onClicked: if (!chosen) picker.request(modelData)
            }
        }
    }

    Text {
        width: picker.width
        visible: text.length > 0
        text: picker.statusMessage
        color: Theme.muted
        font.family: "Google Sans Flex"; font.pixelSize: 11
        wrapMode: Text.Wrap
    }
}
