pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/dock" as Dock

TestCase {
    name: "DockHandoff"
    Dock.DockHandoff { id: handoff }
    SignalSpy { id: ready; target: handoff; signalName: "ready" }
    SignalSpy { id: animate; target: handoff; signalName: "animate" }
    SignalSpy { id: requestFrame; target: handoff; signalName: "requestFrame" }
    function init() {
        handoff.phase = Dock.DockHandoff.Capturing;
        handoff.submittedFrames = 0;
        ready.clear(); animate.clear(); requestFrame.clear();
    }
    function test_backend_waits_for_frozen_texture_and_subsequent_native_buffer() {
        handoff.frameSwapped();
        compare(ready.count, 0);
        verify(!handoff.textureReady);
        handoff.captured();
        verify(handoff.textureReady);
        compare(requestFrame.count, 1);
        handoff.frameSwapped();
        compare(ready.count, 0);
        compare(requestFrame.count, 2);
        handoff.frameSwapped();
        compare(ready.count, 1);
        compare(handoff.phase, Dock.DockHandoff.Submitted);
        handoff.frameSwapped(); handoff.captured();
        compare(ready.count, 1);
    }
    function test_motion_cannot_start_before_backend_commit_and_only_runs_once() {
        handoff.commit();
        compare(animate.count, 0);
        handoff.captured(); handoff.frameSwapped(); handoff.frameSwapped();
        compare(animate.count, 0);
        handoff.commit();
        compare(animate.count, 1);
        compare(handoff.phase, Dock.DockHandoff.Running);
        handoff.commit(); handoff.frameSwapped();
        compare(animate.count, 1);
        handoff.finish();
        compare(handoff.phase, Dock.DockHandoff.Finished);
        verify(handoff.textureReady);
    }
}
