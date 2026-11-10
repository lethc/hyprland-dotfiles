import QtQuick
import QtTest
import "../../services/TickTickReminders.js" as Reminders

TestCase {
    name: "TickTickReminders"
    readonly property real base: Date.UTC(2026, 10, 10, 15, 0)  // 10:00 Lima
    function minutes(n) { return n * 60000; }
    function task(id, offset, extra) {
        return Object.assign({id: id, allDay: false, startsAt: base + minutes(offset), alerts: []}, extra || {});
    }

    function test_upcoming_skips_all_day_and_long_started_tasks() {
        const list = [task("late", 30), task("old", -10), task("soon", 5), task("day", 0, {allDay: true})];
        compare(Reminders.upcoming(list, base).map(t => t.id), ["soon", "late"]);
    }
    function test_without_reminders_a_timed_task_fires_at_start_only() {
        const t = task("a", 0);
        compare(Reminders.triggers(t, {}), [base]);
        compare(Reminders.due([task("b", 15)], base - 1000, base, {}, {}).task, null);
        compare(Reminders.due([t], base - 1000, base, {}, {}).task.id, "a");
    }
    function test_ticktick_reminders_replace_the_default() {
        const t = task("a", 30, {alerts: [base]});
        compare(Reminders.triggers(t, {}), [base]);
        compare(Reminders.due([t], base - 1000, base, {}, {}).task.id, "a");
    }
    function test_all_day_without_reminders_is_silent() {
        compare(Reminders.triggers(task("d", 0, {allDay: true}), {}), []);
    }
    function test_fires_once_and_skips_stale_points() {
        const shown = {}, list = [task("a", 0)];
        let r = Reminders.due(list, base - 1000, base, shown, {});
        r.keys.forEach(k => shown[k] = true);
        compare(Reminders.due(list, base - 1000, base, shown, {}).task, null);
        // Resumed 40 min late: stale.
        compare(Reminders.due([task("b", -40)], base - minutes(60), base, {}, {}).task, null);
    }
    function test_snooze_adds_a_point() {
        const t = task("a", -20);
        const r = Reminders.due([t], base - 1000, base, {}, {a: [base]});
        compare(r.task.id, "a");
    }
    function test_each_task_fires_and_most_urgent_leads() {
        const r = Reminders.due([task("far", 30, {alerts: [base]}), task("now", 0)], base - 1000, base, {}, {});
        compare(r.fired.length, 2);
        compare(r.task.id, "now");
    }
    function test_describe() {
        compare(Reminders.describe(0, false, false), "A tiempo");
        compare(Reminders.describe(-30, false, false), "30 min antes");
        compare(Reminders.describe(-60, false, false), "1 hora antes");
        compare(Reminders.describe(-1440, false, true), "1 day before");
        compare(Reminders.describe(540, true, false), "El mismo día a las 09:00");
        compare(Reminders.describe(-900, true, false), "El día anterior a las 09:00");
    }
    function test_parse_custom() {
        compare(Reminders.parseCustom("10"), -10);
        compare(Reminders.parseCustom("2h"), -120);
        compare(Reminders.parseCustom("1h30m"), -90);
        compare(Reminders.parseCustom("1d"), -1440);
        compare(Reminders.parseCustom("0"), null);
        compare(Reminders.parseCustom("abc"), null);
        compare(Reminders.parseCustom(""), null);
    }
}
