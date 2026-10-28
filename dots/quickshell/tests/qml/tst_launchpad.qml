pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/LaunchpadLogic.js" as Logic

TestCase {
    name: "LaunchpadNavigation"
    function test_adapts_to_small_and_large_monitors() {
        compare(Logic.columns(1280), 7);
        compare(Logic.columns(1366-80), 7);
        compare(Logic.columns(800), 5);
        compare(Logic.columns(400), 3);
    }
    function test_arrows_and_pages_follow_grid_columns() {
        compare(Logic.move(3, "down", 7, 144), 10);
        compare(Logic.move(10, "up", 7, 144), 3);
        compare(Logic.move(10, "left", 7, 144), 9);
        compare(Logic.move(10, "right", 7, 144), 11);
        compare(Logic.move(3, "next", 7, 144), 24);
        compare(Logic.move(24, "previous", 7, 144), 3);
    }
    function test_filtering_and_edges_never_select_missing_app() {
        compare(Logic.move(0, "left", 7, 144), 0);
        compare(Logic.move(143, "right", 7, 144), 143);
        compare(Logic.move(143, "down", 7, 2), 1);
        compare(Logic.move(-1, "down", 7, 1), 0);
        compare(Logic.move(0, "down", 7, 0), -1);
        compare(Logic.move(100, "first", 7, 144), 0);
        compare(Logic.move(0, "last", 7, 144), 143);
    }
}
