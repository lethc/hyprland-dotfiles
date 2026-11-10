import QtQuick
import QtTest
import "../../services/TickTickReminders.js" as Reminders

TestCase {
    name: "TickTickReminders"
    readonly property real base: Date.UTC(2026, 10, 10, 15, 0)  // 10:00 Lima
    readonly property var leads: [60, 30, 15, 5, 0]
    function minutes(n) { return n * 60000; }
    function task(id, offset, extra) {
        return Object.assign({id: id, allDay: false, startsAt: base + minutes(offset), alerts: []}, extra || {});
    }

    function test_upcoming_skips_all_day_and_long_started_tasks() {
        const list = [task("late", 30), task("old", -10), task("soon", 5), task("day", 0, {allDay: true})];
        compare(Reminders.upcoming(list, base).map(t => t.id), ["soon", "late"]);
    }

    function test_lead_point_fires_once_when_clock_passes_it() {
        const shown = {}, list = [task("a", 15)];
        let r = Reminders.due(list, leads, base - 1000, base, shown);
        compare(r.task.id, "a");
        compare(r.at, base);  // the 15-minute point
        r.keys.forEach(k => shown[k] = true);
        r = Reminders.due(list, leads, base - 1000, base, shown);
        compare(r.task, null);
    }

    function test_nothing_fires_between_points() {
        const r = Reminders.due([task("a", 20)], leads, base - 1000, base, {});
        compare(r.task, null);
    }

    function test_stale_points_after_suspend_are_skipped() {
        // Woke up 40 min after the 30-min point; only the recent 5-min point fires.
        const list = [task("a", 5)];
        const r = Reminders.due(list, leads, base - minutes(60), base, {});
        compare(r.at, base);
        compare(r.keys.length, 1);
    }

    function test_ticktick_alerts_and_all_day_tasks() {
        const allDay = task("d", 600, {allDay: true, alerts: [base]});
        const r = Reminders.due([allDay], leads, base - 1000, base, {});
        compare(r.task.id, "d");
        compare(Reminders.triggers(allDay, leads), [base]);
    }

    function test_latest_trigger_wins_when_several_fire() {
        const r = Reminders.due([task("far", 30), task("now", 0)], leads, base - 1000, base, {});
        compare(r.task.id, "now");
        compare(r.keys.length, 2);
    }

    function test_minutes_until() {
        compare(Reminders.minutesUntil(task("a", 15), base), 15);
        compare(Reminders.minutesUntil(task("a", -2), base), -2);
    }
}
