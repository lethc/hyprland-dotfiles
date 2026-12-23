import Quickshell
import Quickshell.Io
import QtQuick
import "../core"

// The files applications opened last, for the dock's menu. Read ahead, and again when the
// shared list changes, so the menu opens at its final size.
Scope {
    id: recent

    property var files: []

    function refresh() {
        if (reader.running)
            settle.restart();
        else
            reader.running = true;
    }

    Component.onCompleted: refresh()

    FileView {
        path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/recently-used.xbel"
        printErrors: false
        watchChanges: true
        onFileChanged: {
            reload();
            settle.restart();
        }
    }
    Timer {
        id: settle
        interval: 1000
        onTriggered: recent.refresh()
    }
    Process {
        id: reader
        command: ["python3", Paths.script("recent-files.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try { recent.files = JSON.parse(this.text); } catch (e) { recent.files = []; }
            }
        }
    }
}
