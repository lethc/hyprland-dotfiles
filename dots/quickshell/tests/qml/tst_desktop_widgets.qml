import QtQuick
import QtTest
import "../../services/DesktopWidgets.js" as Widgets

TestCase {
    name: "DesktopWidgets"
    readonly property var es: ({locale: Qt.locale("es_ES"), tr: (es, en) => es})

    function widget(id, change) {
        return Object.assign({id: id, place: [1, 0], w: 284, h: 100}, change);
    }
    function test_order_keeps_every_widget_once() {
        compare(Widgets.orderOf(undefined), Widgets.IDS);
        compare(Widgets.orderOf(["habits", "x", "habits"]), ["habits"].concat(Widgets.IDS.filter(id => id !== "habits")));
        for (const id of Widgets.IDS) verify(Widgets.title(id, es) !== id && Widgets.detail(id, es) !== "", id);
    }
    function test_the_ones_on_a_side_stack_up() {
        let r = Widgets.stack([widget("a"), widget("b", {h: 200}), widget("c", {place: [0, 0]})], 1366, 744);
        compare(r.a, {x: 1066, y: 16, w: 284, h: 100});
        compare(r.b.y, 128);
        compare([r.c.x, r.c.y], [16, 16]);
        // At the bottom the column grows upwards.
        r = Widgets.stack([widget("a", {place: [1, 1]}), widget("b", {place: [1, 1], h: 200})], 1366, 744);
        compare([r.a.y, r.b.y], [416, 528]);
        // One that is lower down keeps its gap.
        r = Widgets.stack([widget("a"), widget("b", {place: [1, .5]})], 1366, 744);
        compare(r.b.y, 322);
    }
    function test_the_ones_that_do_not_fit_go_to_another_column() {
        const places = list => {
            const r = Widgets.stack(list, 1366, 744);
            return list.map(e => [r[e.id].x, r[e.id].y]);
        };
        compare(places([widget("a", {h: 500}), widget("b", {h: 500}), widget("c")]), [[1066, 16], [770, 16], [770, 528]]);
        // From the left, to the right.
        compare(places([widget("a", {h: 500, place: [0, 0]}), widget("b", {h: 500, place: [0, 0]})]), [[16, 16], [312, 16]]);
        // Below what is already there.
        compare(places([widget("a", {h: 500}), widget("b", {h: 500}), widget("c", {place: [.72, 0]})])[1], [770, 128]);
        // And without room for another column, from the top of the monitor.
        const r = Widgets.stack([widget("a", {h: 500}), widget("b", {h: 500})], 400, 744);
        compare([r.a.y, r.b.y], [0, 512]);
        // A list goes when it would show fewer rows than it needs.
        const list = least => [widget("a", {h: 500}), widget("b", {h: 80 + 5 * 32, rowHeight: 32, rows: 5, least: least})];
        compare(Widgets.fit(list(3), 1366, 744), {b: 3});
        compare(Widgets.fit(list(4), 1366, 744), {b: 5});
    }
    function test_dropping_on_the_second_column() {
        const list = [widget("a", {h: 400}), widget("b", {h: 200}), widget("c", {h: 300}), widget("d", {h: 200})];
        const landed = Widgets.drop(list, "b", 740, 250, 1366, 744);
        compare(landed.order, ["a", "c", "d", "b"]);
        compare(landed.place, [1, 0]);
        compare([landed.spots.d.x, landed.spots.d.y, landed.spots.b.x, landed.spots.b.y], [770, 16, 770, 228]);
    }
    function test_lists_shorten_until_the_column_fits() {
        const list = (id, rows, change) => widget(id, Object.assign({h: 80 + rows * 32, rowHeight: 32, rows: rows}, change));
        compare(Widgets.fit([widget("a"), list("b", 7)], 1366, 744), {b: 7});
        compare(Widgets.fit([widget("a"), list("b", 7), list("c", 5)], 1366, 500), {b: 2, c: 3});
        // Another column has its own room, and one row always stays.
        compare(Widgets.fit([list("b", 7), list("c", 5, {place: [0, 0]})], 1366, 336), {b: 7, c: 5});
        compare(Widgets.fit([list("b", 7)], 1366, 90), {b: 1});
    }
    function test_dropping_on_a_column_joins_it() {
        const list = [widget("a"), widget("b", {h: 200}), widget("c")];
        const at = (id, x, y) => Widgets.drop(list, id, x, y, 1366, 744);
        // Not moved far enough: the same order.
        compare(at("a", 1066, 30).order, ["a", "b", "c"]);
        compare(at("a", 1000, 220).order, ["b", "a", "c"]);
        compare(at("a", 1000, 220).place, [1, 0]);
        compare(at("a", 1066, 340).order, ["b", "c", "a"]);
        compare(at("c", 1066, 0).order, ["c", "a", "b"]);
        compare(at("c", 1066, 0).spots.a.y, 128);
        // Well below the rest it stays where it was let go.
        const low = at("a", 1050, 560);
        compare(low.order, ["b", "c", "a"]);
        compare(low.place[0], 1);
        compare(low.spots.a.y, 560);
        // And away from them, too.
        const away = at("b", 300, 250);
        compare([away.spots.b.x, away.spots.b.y], [300, 250]);
        compare([away.spots.a.y, away.spots.c.y], [16, 128]);
        // Under a column at the bottom, it pushes it up.
        const bottom = Widgets.drop([widget("a", {place: [1, 1]}), widget("b", {place: [0, 0]})], "b", 1066, 644, 1366, 744);
        compare(bottom.order, ["a", "b"]);
        compare([bottom.spots.a.y, bottom.spots.b.y], [516, 628]);
    }
    function test_wording() {
        const habit = change => Object.assign({name: "Leer", icon: "", numeric: false, goal: 1, value: 0, unit: "Count", streak: 0, done: false}, change);
        compare(Widgets.counter(2, 5, es), "2 de 5");
        compare(Widgets.counter(0, 0, es), "");
        compare(Widgets.habitDetail(habit({}), es), "Sin marcar");
        compare(Widgets.habitDetail(habit({done: true}), es), "Hecho");
        compare(Widgets.habitDetail(habit({streak: 1}), es), "1 día seguido");
        compare(Widgets.habitDetail(habit({numeric: true, goal: 8, value: 5, unit: "Cup", streak: 12}), es), "5 de 8 vasos · 12 días seguidos");
        compare(Widgets.habitDetail(habit({numeric: true, goal: 20, value: 5, unit: "dominadas"}), es), "5 de 20 dominadas");
        compare(Widgets.habitIcon(habit({})), "menu_book");
        compare(Widgets.habitIcon(habit({icon: "habit_drink_water"})), "water_drop");
        compare(Widgets.habitIcon(habit({name: "Zzz"})), "task_alt");
        compare(Widgets.taskTime({overdue: false, allDay: true, time: ""}, es), "");
        compare(Widgets.taskTime({overdue: false, allDay: false, time: "10:30"}, es), "10:30");
        compare(Widgets.taskTime({overdue: true, allDay: true, date: "2026-12-21"}, es), "21 dic");
    }
}
