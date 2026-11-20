pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: mode
    // Zero is off; a negative deadline means the session ends manually.
    property double deadline: 0
    property double now: 0
    readonly property bool active: deadline !== 0
    readonly property bool timed: deadline > 0
    readonly property int remainingMinutes: timed ? Math.max(1, Math.ceil((deadline - now) / 60000)) : 0
    readonly property string description: !active ? Language.tr("Desactivado", "Off")
        : timed ? Language.tr("Tiempo restante", "Time remaining") + " · " + remainingMinutes + " min"
        : Language.tr("Hasta desactivar", "Until turned off")

    function start(minutes) {
        if (!Number.isInteger(minutes) || minutes < 0 || minutes > 1440)
            return;
        now = Date.now();
        deadline = minutes === 0 ? -1 : now + minutes * 60000;
    }

    function stop() {
        deadline = 0;
    }

    Timer {
        running: mode.timed
        repeat: true
        interval: 1000
        onTriggered: {
            mode.now = Date.now();
            if (mode.now >= mode.deadline)
                mode.stop();
        }
    }

    IpcHandler {
        target: "presentation"
        function start(minutes: int): void { mode.start(minutes); }
        function stop(): void { mode.stop(); }
        function status(): string {
            return JSON.stringify({active: mode.active, remainingMinutes: mode.remainingMinutes, timed: mode.timed});
        }
    }
}
