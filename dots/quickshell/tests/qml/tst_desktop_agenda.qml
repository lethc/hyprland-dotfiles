import QtQuick
import QtTest
import "../../services/DesktopAgenda.js" as Agenda

TestCase {
    name: "DesktopAgenda"
    readonly property var es: ({locale: Qt.locale("es_ES"), tr: (es, en) => es})
    readonly property string today: "2026-12-25"  // Friday.

    function at(hour, minute) { return new Date(2026, 11, 25, hour, minute || 0).getTime(); }
    function task(id, change) { return Object.assign({id: id, title: id, priority: 0, allDay: true, time: "", until: "", date: today, endDate: today, startsAt: at(0), overdue: false}, change); }
    function timed(id, hour, minute, until, change) {
        const pad = n => (n < 10 ? "0" : "") + n;
        return task(id, Object.assign({allDay: false, time: pad(hour) + ":" + pad(minute), until: until || "", startsAt: at(hour, minute)}, change));
    }
    function test_the_next_task_and_the_one_after() {
        const tasks = [timed("study", 18, 30), timed("bank", 16, 0, "16:30"), task("shop"), task("dinner", {date: "2026-12-26", endDate: "2026-12-26"})];
        let m = Agenda.moment(tasks, at(15, 25));
        compare([m.task.id, m.running, m.minutes, m.after.id], ["bank", false, 35, "study"]);
        compare(Agenda.headline(m, es), "En 35 min");
        fuzzyCompare(m.share, 25 / 60, .001);
        compare(Agenda.clock(m.task), "16:00–16:30");
        m = Agenda.moment(tasks, at(16, 18));
        compare([m.task.id, m.running, m.minutes, m.after.id], ["bank", true, 12, "study"]);
        fuzzyCompare(m.share, .6, .001);
        compare(Agenda.headline(m, es), "Quedan 12 min");
        m = Agenda.moment(tasks, at(16, 30));
        compare([m.task.id, m.minutes, m.after.id], ["study", 120, "dinner"]);
        compare(Agenda.headline(m, es), "En 2 h");
        // Without an end it is the current one for a quarter of an hour.
        m = Agenda.moment(tasks, at(18, 35));
        compare(Agenda.headline(m, es), "Empezó hace 5 min");
        m = Agenda.moment(tasks, at(18, 45));
        compare([m.task, m.after.id], [null, "dinner"]);
        m = Agenda.moment(null, at(12));
        compare([m.task, m.after], [null, null]);
    }
    function test_a_week_counts_the_open_tasks() {
        const tasks = [task("late", {date: "2026-12-21", endDate: "2026-12-21"}), task("trip", {date: "2026-12-26", endDate: "2026-12-28"}), task("a"), task("b")];
        let w = Agenda.week(tasks, today, 0, 1);
        compare(w.days.map(d => d.number), [21, 22, 23, 24, 25, 26, 27]);
        compare(w.days.map(d => d.count), [1, 0, 0, 0, 2, 1, 1]);
        compare(w.total, 4);
        verify(w.days[4].today && w.days[3].past && !w.days[5].past);
        compare(Agenda.weekTitle(w, 0, es), "Semana");
        w = Agenda.week(tasks, today, 1, 1);
        compare([w.days[0].day, w.total], ["2026-12-28", 1]);
        compare(Agenda.weekTitle(w, 1, es), "28 dic – 3 ene");
        compare(Agenda.week(tasks, today, 0, 0).days[0].day, "2026-12-20");
        // The next ones once each, or a day's.
        compare(Agenda.agenda(tasks, today, "").map(e => e.task.id), ["a", "b", "trip"]);
        compare(Agenda.agenda(tasks, today, "2026-12-27").map(e => e.task.id), ["trip"]);
        compare(Agenda.agenda(tasks, today, "2026-12-24"), []);
    }
    function test_days_by_name() {
        compare(["2026-12-25", "2026-12-26", "2026-12-27", "2026-12-31", "2027-01-01", "2026-12-20"].map(day => Agenda.dayLabel(day, today, es)),
                ["Hoy", "Mañana", "Domingo", "Jueves", "1 ene", "20 dic"]);
    }
    function test_progress_of_seven_days() {
        const p = Agenda.progress([{date: "2026-12-25"}, {date: "2026-12-25"}, {date: "2026-12-19"}, {date: "2026-12-18"}], today);
        compare(p.days.map(d => d.count), [1, 0, 0, 0, 0, 0, 2]);
        compare([p.today, p.total, p.most, p.days[6].today], [2, 3, 2, true]);
        compare(Agenda.progress(null, today).most, 0);
    }
}
