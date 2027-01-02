import QtQuick
import QtTest
import "../../modules/screenshot/Region.js" as Region
import "../../modules/screenshot/Annotations.js" as Draw
import "../../services/ScreenshotLogic.js" as Logic

TestCase {
    name: "Screenshot"
    readonly property var style: ({colour: "#ff5252", width: 4, font: "Sans", size: 20})

    function drawn(tool, ...points) {
        let shape = Draw.create(tool, points[0][0], points[0][1], style);
        for (const [x, y] of points.slice(1))
            shape = Draw.extend(shape, x, y, false);
        return shape;
    }

    function test_options_survive_any_file() {
        const usual = Logic.options("");
        for (const text of ["{", "null", "[]", '{"colour": "red", "width": "9", "size": -4e99, "background": "blue", "save": 1}'])
            compare(Logic.options(text), Object.assign({}, usual, text.includes("size") ? {size: 8} : {}), text);
        const kept = {background: "transparent", save: true, colour: "#40c9d8", width: 7, font: "Lora", size: 32};
        compare(Logic.options(JSON.stringify(kept)), kept);
        compare(Logic.background("system", "light"), "#ffffff");
        compare(Logic.background("system", "dark"), "#000000");
        compare(Logic.background("real", "dark"), "real");
    }
    function test_answers_of_the_script() {
        compare(Logic.answer('noise\n{"file": "a"}\n').file, "a");
        verify(Logic.answer("").error);
        verify(Logic.answer("Traceback").error);
    }
    function test_scrolling_takes_the_part_of_a_window() {
        const windows = [{id: "a", x: 0, y: 0, width: 600, height: 700}, {id: "b", x: 600, y: 0, width: 700, height: 700}];
        const found = Region.scrollable(windows, {x: 500, y: 100, width: 600, height: 900});
        compare(found.window.id, "b");
        compare(found.box, {x: 600, y: 100, width: 500, height: 600});
        compare(Region.scrollable(windows, {x: 10, y: 10, width: 30, height: 300}), null);
        compare(Region.scrollable([], {x: 0, y: 0, width: 300, height: 300}), null);
    }
    function test_region_is_whole_pixels_inside_the_monitor() {
        compare(Region.snap({x: -5, y: 10.4, width: 60.3, height: 800}, 1366, 768, 1), {x: 0, y: 10, width: 55, height: 758});
        // At 1.25 a pixel of the picture is 0.8 of the desktop's.
        const box = Region.snap({x: 10.3, y: 0, width: 100.2, height: 50}, 1000, 600, 1.25);
        for (const value of Region.pixels(box, 1.25))
            compare(value, Math.round(value));
        compare(box.x, 10.4);
    }
    function test_grabs_hold_every_pixel() {
        for (const scale of [1, 1.25, 1.5, 128 / 120, 1.6, 2]) {
            for (const length of [1, 440, 753, 1919]) {
                const units = Region.grabLength(length, scale), pixels = units * scale;
                fuzzyCompare(pixels, Math.round(pixels), .01);
                verify(pixels >= length - .01 && pixels < length + 130, scale + " " + length);
            }
        }
        compare(Region.grabLength(753, 1), 753);
    }
    function test_region_turns_over_past_its_opposite_edge() {
        const box = {x: 100, y: 100, width: 50, height: 50};
        compare(Region.resize(box, "e", 60, 0), {x: 60, y: 100, width: 40, height: 50});
        compare(Region.resize(box, "se", 200, 130, true), {x: 100, y: 100, width: 100, height: 100});
        compare(Region.resize(box, "nw", 80, 90, true), {x: 80, y: 80, width: 70, height: 70});
    }
    function test_region_handles_and_edges() {
        const box = {x: 100, y: 100, width: 200, height: 100};
        compare(Region.handleAt(box, 102, 99, 6, true), "nw");
        compare(Region.handleAt(box, 150, 198, 6, true), "s");
        compare(Region.handleAt(box, 150, 198, 6, false), "");
        compare(Region.handleAt(box, 150, 150, 6, true), "");
        compare(Region.handleAt(box, 400, 100, 6, true), "");
    }
    function test_region_moves_without_leaving() {
        compare(Region.move({x: 10, y: 10, width: 100, height: 100}, -50, 900, 1366, 768), {x: 0, y: 668, width: 100, height: 100});
    }
    function test_windows_of_a_second_monitor() {
        const screen = {x: 1366, y: 0, width: 1920, height: 1080};
        const windows = [{id: "a", x: 0, y: 0, width: 1366, height: 768}, {id: "b", x: 1300, y: 10, width: 200, height: 100}, {id: "c", x: 1400, y: 20, width: 50, height: 50}];
        const local = Region.localWindows(windows, screen);
        compare(local.map(window => window.id), ["b", "c"]);
        compare(local[0].x, 0);
        compare(local[0].width, 134);
        compare(local[0].whole.x, -66);
        compare(Region.windowsAt(local, 40, 30).map(window => window.id), ["c", "b"]);
    }
    function test_bar_goes_where_it_fits() {
        const screen = {width: 1366, height: 768}, bar = {width: 400, height: 90};
        compare(Region.barPlace({x: 400, y: 300, width: 200, height: 100}, bar, screen).y, 198);
        compare(Region.barPlace({x: 400, y: 20, width: 200, height: 100}, bar, screen).y, 132);
        const inside = Region.barPlace({x: 0, y: 0, width: 1366, height: 768}, bar, screen);
        verify(inside.y + 90 <= 768 && inside.y > 500);
        compare(Region.barPlace({x: 0, y: 300, width: 20, height: 20}, bar, screen).x, 12);
    }

    function test_every_tool_has_a_button() {
        for (const family of Object.keys(Draw.FAMILIES))
            for (const tool of Draw.FAMILIES[family])
                compare(Draw.familyOf(tool), family);
    }
    function test_click_without_moving_draws_nothing_but_points() {
        for (const tool of ["rectangle", "ellipse-filled", "arrow", "curve", "double", "line", "mosaic", "polyline"])
            verify(!Draw.worthKeeping(drawn(tool, [10, 10], [11, 11])), tool);
        for (const tool of ["badge", "pencil", "highlighter"])
            verify(Draw.worthKeeping(drawn(tool, [10, 10])), tool);
        verify(!Draw.worthKeeping(drawn("text", [10, 10])));
    }
    function test_every_drawing_has_finite_paths() {
        for (const tool of ["rectangle", "rectangle-filled", "ellipse", "ellipse-filled", "arrow", "polyline", "curve", "line", "double", "pencil", "highlighter"]) {
            for (const end of [[10, 10], [10.2, 10], [14, 10], [10, 90], [200, 120], [-30, -5]]) {
                const paths = Draw.paths(drawn(tool, [10, 10], end));
                verify(!/NaN|Infinity|undefined/.test((paths.line || "") + (paths.fill || "")), tool + " " + end);
            }
            const whole = Draw.paths(drawn(tool, [10, 10], [200, 120]));
            verify((whole.line || "") + (whole.fill || ""), tool);
        }
    }
    function test_arrow_ends_where_the_pointer_was() {
        const arrow = drawn("arrow", [0, 0], [100, 0]), paths = Draw.paths(arrow);
        verify(paths.fill.startsWith("M100.00 0.00"));
        // The line stops under the head instead of showing past its tip.
        verify(Number(paths.line.split("L")[1].split(" ")[0]) < 90);
    }
    function test_shift_straightens() {
        let shape = Draw.extend(Draw.create("line", 0, 0, style), 100, 8, true);
        fuzzyCompare(shape.points[1].y, 0, .001);
        shape = Draw.extend(Draw.create("rectangle", 50, 50, style), 20, 40, true);
        compare(shape.points[1], {x: 20, y: 20});
        shape = Draw.extend(drawn("pencil", [0, 0], [5, 5], [9, 20]), 60, 2, true);
        compare(shape.points.length, 2);
    }
    function test_polyline_keeps_its_corners() {
        let shape = Draw.create("polyline", 0, 0, style);
        shape = Draw.extend(shape, 50, 0, false);
        shape = Draw.edit(shape, {points: shape.points.concat([{x: 50, y: 0}])});
        shape = Draw.extend(shape, 50, 80, false);
        compare(shape.points, [{x: 0, y: 0}, {x: 50, y: 0}, {x: 50, y: 80}]);
    }
    function test_choosing_what_is_drawn() {
        const shapes = [drawn("rectangle", [0, 0], [100, 100]), drawn("rectangle-filled", [20, 20], [60, 60]), drawn("line", [0, 200], [100, 200]), drawn("ellipse", [200, 0], [300, 100])];
        compare(Draw.shapeAt(shapes, 50, 50), 1);
        compare(Draw.shapeAt(shapes, 80, 80), -1);
        compare(Draw.shapeAt(shapes, 101, 50), 0);
        compare(Draw.shapeAt(shapes, 50, 204), 2);
        compare(Draw.shapeAt(shapes, 250, 50), -1);
        compare(Draw.shapeAt(shapes, 300, 50), 3);
        compare(Draw.shapeAt(shapes, 203, 3), -1);
    }
    function test_handles_reshape() {
        let curve = drawn("curve", [0, 0], [100, 0]);
        const centre = Draw.handles(curve)[1];
        curve = Draw.reshape(curve, 1, 50, 40, false);
        fuzzyCompare(Draw.handles(curve)[1].x, 50, .01);
        fuzzyCompare(Draw.handles(curve)[1].y, 40, .01);
        verify(centre.y < 0);
        const pencil = Draw.reshape(drawn("pencil", [0, 0], [10, 10], [20, 0]), "e", 40, 0, false);
        compare(pencil.points.map(point => point.x), [0, 20, 40]);
        // A level line has no height to divide by.
        verify(Draw.reshape(drawn("pencil", [0, 5], [10, 5]), "s", 0, 30, false).points.every(point => isFinite(point.y)));
        compare(Draw.move(drawn("badge", [5, 5]), 3, -2).points, [{x: 8, y: 3}]);
    }
    function test_numbers_go_on_from_the_highest() {
        const badge = number => Draw.edit(drawn("badge", [0, 0]), {number: number});
        compare(Draw.nextNumber([]), 1);
        compare(Draw.nextNumber([badge(1), badge(4), drawn("line", [0, 0], [9, 9])]), 5);
    }
    function test_undo_and_redo() {
        let state = Draw.history();
        state = Draw.commit(state, ["a"]);
        state = Draw.commit(state, ["a", "b"]);
        state = Draw.undo(state);
        compare(state.shapes, ["a"]);
        state = Draw.undo(Draw.undo(state));
        compare(state.shapes, []);
        state = Draw.redo(state);
        compare(state.shapes, ["a"]);
        state = Draw.commit(state, ["c"]);
        compare(Draw.redo(state).shapes, ["c"]);
    }
}
