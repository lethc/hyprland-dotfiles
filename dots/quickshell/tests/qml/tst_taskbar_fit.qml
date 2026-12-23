import QtQuick
import QtTest
import "../../core/TaskbarFit.js" as Fit
TestCase {
    name: "TaskbarFit"
    // Claude and Google Chrome, then five applications, as the laptop's bar measures them.
    readonly property var two: [75, 124]
    readonly property var five: [75, 75, 124, 79, 82]
    function test_names_stay_while_they_all_fit() {
        // 2 px between segments and 2 px around them.
        compare(Fit.fit(two, 1, 205), {mode: "names", widths: [75, 124], width: 205});
        compare(Fit.fit(two, 1, 204).mode, "active");
        compare(Fit.fit(five, 2, 447).mode, "names");
        // Alone, an application is the whole capsule.
        compare(Fit.fit([75], 0, 75), {mode: "names", widths: [75], width: 75});
        compare(Fit.fit([], -1, 0), {mode: "names", widths: [], width: 0});
    }
    function test_the_active_name_survives_longest() {
        compare(Fit.fit(two, 1, 158), {mode: "active", widths: [26, 124], width: 156});
        compare(Fit.fit(two, 0, 158), {mode: "active", widths: [75, 26], width: 107});
        compare(Fit.fit(five, 2, 250).widths, [26, 26, 124, 26, 26]);
    }
    function test_a_long_active_name_is_shortened_before_it_is_dropped() {
        const one = Fit.fit([180], 0, 120);
        compare(one, {mode: "active", widths: [120], width: 120});
        compare(Fit.fit([180], 0, 89).mode, "icons");
    }
    function test_icons_alone_when_nothing_else_fits() {
        compare(Fit.fit(five, 2, 158), {mode: "icons", widths: [26, 26, 26, 26, 26], width: 142});
        compare(Fit.fit(two, -1, 158).mode, "icons");
    }
    function test_never_wider_than_the_room_unless_even_the_icons_overflow() {
        for (let room = 142; room < 460; ++room)
            verify(Fit.fit(five, 2, room).width <= room, room);
    }
}
