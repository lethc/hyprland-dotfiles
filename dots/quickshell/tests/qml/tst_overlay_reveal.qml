pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../widgets"

TestCase {
    name: "OverlayReveal"
    OverlayReveal { id: reveal }

    function init() {
        reveal.shown = false;
        tryCompare(reveal, "progress", 0, 1000);
    }
    function cleanup() {
        reveal.shown = false;
        tryCompare(reveal, "progress", 0, 1000);
    }
    function test_surface_is_retained_until_exit_finishes() {
        reveal.shown = true;
        verify(reveal.retained);
        tryCompare(reveal, "progress", 1, 1000);
        reveal.shown = false;
        verify(reveal.retained);
        verify(reveal.progress > 0);
        tryCompare(reveal, "progress", 0, 1000);
        verify(!reveal.retained);
    }
    function test_cancel_before_first_frame_cannot_reopen_surface() {
        reveal.shown = true;
        reveal.shown = false;
        wait(50);
        compare(reveal.progress, 0);
        verify(!reveal.retained);
    }
    function test_reopen_during_exit_reverses_without_resetting() {
        reveal.shown = true;
        tryCompare(reveal, "progress", 1, 1000);
        reveal.shown = false;
        wait(60);
        const midway = reveal.progress;
        verify(midway > 0 && midway < 1);
        reveal.shown = true;
        fuzzyCompare(reveal.progress, midway, 0.01);
        verify(reveal.retained);
        tryCompare(reveal, "progress", 1, 1000);
    }
    function test_close_during_entry_does_not_flash_complete_state() {
        reveal.shown = true;
        wait(60);
        const midway = reveal.progress;
        verify(midway > 0 && midway < 1);
        reveal.shown = false;
        verify(reveal.progress <= midway);
        tryCompare(reveal, "progress", 0, 1000);
        // A progress almost at 0 already compares equal to it.
        tryCompare(reveal, "retained", false, 100);
    }
}
