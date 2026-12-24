pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "AudioCaptureLogic.js" as Logic

// Who is recording audio now, straight from PipeWire: the bar's recording control and its popup.
// The state of a link and the properties of a stream only arrive while they are tracked.
Scope {
    id: capture

    readonly property var links: Pipewire.linkGroups.values.filter(group => Logic.isCapture(group))
    // [{appId, appName, iconName, desktopId, process, pid, microphone, system, devices, pages}]
    readonly property var recorders: Logic.recorders(links, PwLinkState.Active).filter(app => app.process !== announced)
    // A process with a control of its own while it records: the screen recorder.
    property string announced: ""
    readonly property bool recording: recorders.length > 0

    PwObjectTracker {
        objects: capture.links
    }
    PwObjectTracker {
        objects: [...new Set(capture.links.map(group => group.target))]
    }
}
