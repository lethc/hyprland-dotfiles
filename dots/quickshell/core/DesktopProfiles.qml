pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: profiles

    property var entries: []
    property var connected: []
    property string status: ""
    property string error: ""
    readonly property bool busy: worker.running

    function request(action: string, name: string): void {
        if (busy)
            return;
        const command = ["python3", Paths.script("desktop-profiles.py"),
                         Paths.desktopProfilesState, action];
        if (name)
            command.push("--", name);
        status = "";
        error = "";
        worker.command = command;
        worker.running = true;
    }

    Process {
        id: worker
        stdout: StdioCollector { id: reply }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || exitStatus !== 0) {
                profiles.error = "unavailable";
                return;
            }
            try {
                const result = JSON.parse(reply.text);
                if (result.error) {
                    profiles.error = result.error;
                    return;
                }
                profiles.entries = result.profiles;
                profiles.connected = result.connected;
                profiles.status = result.status;
            } catch (_) {
                profiles.error = "unavailable";
            }
        }
    }
}
