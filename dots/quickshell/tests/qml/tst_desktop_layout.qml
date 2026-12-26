import QtQuick
import QtTest
import "../../services/DesktopLayout.js" as Layout

TestCase {
    name: "DesktopLayout"

    function item(name, extra) {
        return Object.assign({name: name, label: name, dir: false, kind: "documents", size: 0, mtime: 0, ctime: 0}, extra || {});
    }

    function test_cells_scale_with_icon_size() {
        compare(Layout.iconSize(1), 48);
        compare(Layout.iconSize(99), 96);
        compare(Layout.iconSize(-3), 32);
        const c = Layout.cell(1);
        compare(c.w, 94);
        compare(c.h, 112);
        const dims = Layout.grid(1000, 640, c);
        compare(dims.cols, 10);
        compare(dims.rows, 5);
        compare(Layout.cellAt(8 + 94 * 2 + 5, 8 + 112 + 3, c, dims).col, 2);
        compare(Layout.cellAt(5000, 5000, c, dims).row, 4);
    }

    function test_sort_keeps_folders_first_and_numeric_names() {
        const items = [item("b10.txt"), item("b2.txt"), item("Zeta", {dir: true}), item("alpha", {dir: true})];
        compare(Layout.sorted(items, "name").map(i => i.name), ["alpha", "Zeta", "b2.txt", "b10.txt"]);
        const timed = [item("old", {mtime: 1}), item("new", {mtime: 9})];
        compare(Layout.sorted(timed, "mtime").map(i => i.name), ["new", "old"]);
        const sized = [item("small", {size: 1}), item("big", {size: 10})];
        compare(Layout.sorted(sized, "size").map(i => i.name), ["big", "small"]);
    }

    function test_auto_arrange_is_column_major() {
        const dims = {cols: 3, rows: 2};
        const result = Layout.arrange([item("c"), item("a"), item("b")], {}, [], true, dims, "name");
        compare(result.cells.a.col, 0); compare(result.cells.a.row, 0);
        compare(result.cells.b.col, 0); compare(result.cells.b.row, 1);
        compare(result.cells.c.col, 1); compare(result.cells.c.row, 0);
    }

    function test_free_layout_keeps_saved_cells_and_fills_gaps() {
        const dims = {cols: 4, rows: 3};
        const items = [item("a"), item("b"), item("c"), item("d")];
        const result = Layout.arrange(items, {a: [3, 2], b: [3, 2], c: [9, 9]}, [], false, dims, "name");
        compare(result.cells.a.col, 3); compare(result.cells.a.row, 2);
        // b collides with a and c is outside the grid: both take the first free cells.
        compare(result.cells.b.col, 0); compare(result.cells.b.row, 0);
        compare(result.cells.c.col, 0); compare(result.cells.c.row, 1);
        compare(result.cells.d.col, 0); compare(result.cells.d.row, 2);
    }

    function test_free_move_keeps_group_shape_and_avoids_overlap() {
        const dims = {cols: 5, rows: 4};
        const cells = {a: {col: 0, row: 0}, b: {col: 0, row: 1}, x: {col: 3, row: 2}};
        const moved = Layout.moveFree(cells, ["a", "b"], "a", {col: 2, row: 1}, dims);
        compare(moved.a, [2, 1]);
        compare(moved.b, [2, 2]);
        compare(moved.x, [3, 2]);
        // Dropping onto an occupied cell finds the nearest free one.
        const blocked = Layout.moveFree(cells, ["a"], "a", {col: 3, row: 2}, dims);
        verify(!(blocked.a[0] === 3 && blocked.a[1] === 2));
        compare(Math.max(Math.abs(blocked.a[0] - 3), Math.abs(blocked.a[1] - 2)), 1);
        // Near the edge the group is clamped inside the grid.
        const edge = Layout.moveFree(cells, ["a", "b"], "a", {col: 4, row: 3}, dims);
        verify(edge.b[1] <= 3);
    }

    function test_auto_move_reorders() {
        compare(Layout.moveAuto(["a", "b", "c", "d"], ["a"], 3), ["b", "c", "a", "d"]);
        compare(Layout.moveAuto(["a", "b", "c", "d"], ["c", "d"], 0), ["c", "d", "a", "b"]);
        compare(Layout.moveAuto(["a", "b"], ["a"], 99), ["b", "a"]);
    }

    function test_partition_only_when_organized() {
        const items = [item("p.png", {kind: "pictures"}), item("s.mp3", {kind: "music"}), item("z.zip", {kind: "others"}), item("app", {kind: "apps"})];
        let parts = Layout.partition(items, {organized: false});
        compare(parts.collections.length, 0);
        compare(parts.loose.length, 4);
        parts = Layout.partition(items, {organized: true});
        compare(parts.collections.map(c => c.id), ["pictures", "music"]);
        compare(parts.loose.map(i => i.name), ["z.zip", "app"]);
        parts = Layout.partition(items, {organized: true, excluded: ["s.mp3"], categories: {apps: true}});
        compare(parts.collections.map(c => c.id), ["apps", "pictures"]);
        compare(parts.loose.map(i => i.name), ["s.mp3", "z.zip"]);
    }

    function test_collections_stack_from_right_and_share_height() {
        const c = Layout.cell(1);
        const many = [];
        for (let i = 0; i < 40; ++i) many.push(item("p" + i));
        const collections = [{id: "pictures", items: many}, {id: "music", items: [item("m")]}, {id: "folders", items: [item("f"), item("g")]}];
        const layout = Layout.collectionLayout(collections, 1600, 900, c, {});
        compare(layout.rects.length, 3);
        for (const r of layout.rects) {
            verify(r.x + r.w <= 1600 - Layout.MARGIN + 0.5);
            verify(r.h >= Layout.COLLECTION_HEADER);
        }
        // Small collections only take what they need; the big one scrolls.
        compare(layout.rects[1].h, Layout.COLLECTION_HEADER + c.h + Layout.COLLECTION_PADDING);
        verify(layout.rects[0].h > layout.rects[1].h);
        verify(layout.rects[2].y + layout.rects[2].h <= 900 - Layout.MARGIN + 1);
        verify(layout.freeWidth <= layout.rects[0].x);
        // Collapsed collections shrink to their header.
        const folded = Layout.collectionLayout(collections, 1600, 900, c, {music: true});
        compare(folded.rects[1].h, Layout.COLLECTION_HEADER);
        // A short screen opens a second column to the left.
        const narrow = Layout.collectionLayout(collections, 1600, 330, c, {});
        verify(narrow.rects.some(r => r.x < layout.rects[0].x));
    }

    function test_icons_keep_clear_of_a_widget() {
        const c = Layout.cell(1), dims = {cols: 4, rows: 3};
        const under = Layout.cellsUnder({x: Layout.MARGIN + 5, y: Layout.MARGIN + 5, w: c.w, h: 20}, c, dims);
        compare(Object.keys(under).sort(), ["0:0", "1:0"]);
        compare(Layout.cellsUnder(null, c, dims), {});
        const items = [item("a"), item("b"), item("c")];
        const free = Layout.arrange(items, {a: [0, 0], b: [2, 2]}, [], false, dims, "name", under).cells;
        compare(free.a, {col: 0, row: 1});
        compare(free.b, {col: 2, row: 2});
        // Without the widget the saved place is used again.
        compare(Layout.arrange(items, {a: [0, 0]}, [], false, dims, "name").cells.a, {col: 0, row: 0});
        const auto = Layout.arrange(items, {}, [], true, dims, "name", under).cells;
        compare([auto.a, auto.b, auto.c], [{col: 0, row: 1}, {col: 0, row: 2}, {col: 1, row: 1}]);
        compare(Layout.orderAt({col: 1, row: 1}, dims, under), 2);
        // A drop on the widget lands beside it.
        compare(Layout.moveFree({a: {col: 3, row: 2}}, ["a"], "a", {col: 0, row: 0}, dims, under).a, [0, 1]);
    }
}
