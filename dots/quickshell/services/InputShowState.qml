pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "InputShowLogic.js" as Logic

// The keys and the clicks that a screen recording shows, if it was asked to. They are only read
// while it records: not in a pause, and not where a password is typed (scripts/input-watch.py).
Scope {
    id: input

    // Shared ScreenRecorderState.
    required property var recorder
    // In one value, so that the reader starts once and knowing everything it has to tell.
    readonly property string wanted: recorder.phase !== "recording" ? "" : [recorder.state.keys ? "--keys" : "", recorder.state.clicks ? "--clicks" : ""].filter(flag => flag).join(" ")
    readonly property bool keys: wanted.includes("--keys")
    readonly property bool clicks: wanted.includes("--clicks")
    property var pills: []
    // Its last pills stay while they fade out.
    property bool shown: false
    signal clicked(string button, real x, real y)

    function receive(line) {
        let event = null;
        try {
            event = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (SecretInput.typing && !event.click)
            event = {hide: true};
        if (event.click)
            clicked(event.click, event.x, event.y);
        const next = Logic.add(shown ? pills : [], event);
        if (next.length)
            pills = next;
        shown = next.length > 0;
        if (shown)
            hide.restart();
    }
    function areaOf(screen) {
        return Logic.area(screen, recorder.state.output, recorder.state.region);
    }

    function follow() {
        reader.running = false;
        if (!wanted) {
            shown = false;
            return;
        }
        reader.command = ["python3", Paths.script("input-watch.py")].concat(wanted.split(" "));
        reader.running = true;
    }
    onWantedChanged: follow()
    Component.onCompleted: if (wanted) follow()
    onShownChanged: if (!shown) hide.stop()
    Timer {
        id: hide
        interval: 1800
        onTriggered: input.shown = false
    }
    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => input.receive(line)
        }
    }
}
