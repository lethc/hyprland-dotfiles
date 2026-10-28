pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/LauncherGeometry.js" as Geometry

TestCase {
    name: "LauncherGeometry"
    function dock(position, enabled = true) {
        return {enabled: enabled, position: position, iconSize: 48,
                magnification: 1.45, padding: 15, margin: 10};
    }
    function test_small_monitor_leaves_dock_and_bar_clear() {
        const area = Geometry.bounds(1366, 768, 24, dock("bottom"));
        // Normal results, grids, previews and preferences all stay above the dock.
        for (const preferred of [260, 550, 632, 650, 740]) {
            const h = Geometry.height(preferred, area);
            const y = area.y + (area.height - h) / 2;
            verify(y - 10 > 24); // Entry animation also clears the bar.
            verify(y + h < 768 - (48 * 1.45 + 30 + 10));
            verify(h <= area.height);
        }
        verify(Geometry.height(632, area) < 540);
    }
    function test_large_monitor_keeps_normal_result_capacity() {
        const area = Geometry.bounds(1920, 1080, 24, dock("bottom"));
        compare(Geometry.height(632, area), 632);
        compare(Geometry.height(650, area), 650);
    }
    function test_side_docks_and_disabled_dock() {
        const left = Geometry.bounds(1366, 768, 24, dock("left"));
        const right = Geometry.bounds(1366, 768, 24, dock("right"));
        verify(left.x > 48 * 1.45 + 30 + 10);
        compare(left.width, right.width);
        verify(right.x + right.width < 1366 - (48 * 1.45 + 30 + 10));
        const disabled = Geometry.bounds(1366, 768, 24, dock("bottom", false));
        compare(disabled.height, 768 - 24 - 48);
        verify(disabled.height > Geometry.bounds(1366, 768, 24, dock("bottom")).height);
    }
    function test_large_dock_at_different_logical_resolutions() {
        const large = {enabled: true, position: "bottom", iconSize: 80,
                       magnification: 1.8, padding: 24, margin: 32};
        for (const screen of [{w: 1280, h: 720}, {w: 1536, h: 864}]) {
            const area = Geometry.bounds(screen.w, screen.h, 24, large);
            const h = Geometry.height(650, area);
            verify(area.y + (area.height + h) / 2 < screen.h - (144 + 48 + 32));
        }
    }
}
