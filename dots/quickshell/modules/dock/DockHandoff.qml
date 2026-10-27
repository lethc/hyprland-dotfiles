pragma ComponentBehavior: Bound
import QtQuick

// A frozen texture must be published before the compositor replaces the real
// window. Count submitted frames rather than guessing with a millisecond timer.
QtObject {
    id: handoff
    enum Phase { Capturing, Publishing, Submitted, Running, Finished }
    property int phase: DockHandoff.Capturing
    property int submittedFrames: 0
    readonly property bool textureReady: phase !== DockHandoff.Capturing
    signal requestFrame
    signal ready
    signal animate
    function captured() {
        if (phase !== DockHandoff.Capturing) return;
        phase = DockHandoff.Publishing;
        requestFrame();
    }
    function frameSwapped() {
        if (phase !== DockHandoff.Publishing) return;
        // The capture-complete signal may be queued with the preceding swap.
        // A second swap guarantees the published image is in a native buffer.
        if (++submittedFrames < 2) {
            requestFrame();
            return;
        }
        phase = DockHandoff.Submitted;
        ready();
    }
    function commit() {
        if (phase !== DockHandoff.Submitted) return;
        phase = DockHandoff.Running;
        animate();
    }
    function finish() {
        if (phase === DockHandoff.Running) phase = DockHandoff.Finished;
    }
}
