pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../modules/dock" as Dock

TestCase {
    name: "DockLaunchBounce"
    when: windowShown
    width: 200; height: 140
    visible: true
    Dock.DockBounce { id: bounce; amplitude: 18 }
    function init() { bounce.cancel(); bounce.enabled = true; }
    function cleanup() { bounce.cancel(); }
    function test_launch_rises_and_returns_to_rest() {
        bounce.play();
        verify(bounce.running);
        tryVerify(() => bounce.offset > 4, 250);
        verify(bounce.offset <= bounce.amplitude);
        tryCompare(bounce, "running", false, 1100);
        compare(bounce.offset, 0);
    }
    function test_drag_or_fullscreen_cancels_without_leaving_icon_displaced() {
        bounce.play();
        tryVerify(() => bounce.offset > 4, 250);
        bounce.enabled = false;
        compare(bounce.running, false);
        compare(bounce.offset, 0);
        bounce.play();
        compare(bounce.running, false);
        bounce.enabled = true;
        bounce.play();
        verify(bounce.running);
    }
    function test_rapid_launches_do_not_snap_icon_back_mid_flight() {
        bounce.play();
        tryVerify(() => bounce.offset > 5, 250);
        const before = bounce.offset;
        bounce.play();
        compare(bounce.offset, before);
        verify(bounce.running);
        tryCompare(bounce, "running", false, 1100);
        compare(bounce.offset, 0);
    }
}
