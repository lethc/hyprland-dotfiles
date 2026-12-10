import QtQuick
import QtTest
import "../../services/TickTickAgenda.js" as Agenda

TestCase {
    name: "CalendarHabits"

    function day(date) {
        return new Date(2026, 11, date, 12);
    }
    function habit(change) {
        return Object.assign({id: "h", name: "Leer", numeric: false, goal: 1, step: 1, unit: "Count", total: 2,
            start: "2026-12-01", skip: [], weekdays: [], interval: 1, timesPerWeek: 0, checkins: {}}, change);
    }
    function done() {
        return {value: 1, done: true};
    }

    function test_due_follows_the_schedule() {
        verify(Agenda.due(habit({}), day(9)));
        verify(!Agenda.due(habit({}), new Date(2026, 10, 30, 12)));
        verify(!Agenda.due(habit({skip: ["2026-12-09"]}), day(9)));
        const mondays = habit({weekdays: [1]});
        verify(Agenda.due(mondays, day(7)));
        verify(!Agenda.due(mondays, day(9)));
        const alternate = habit({interval: 2});
        verify(Agenda.due(alternate, day(9)));
        verify(!Agenda.due(alternate, day(8)));
    }
    function test_pending_today_keeps_the_streak() {
        const read = habit({checkins: {"2026-12-07": done(), "2026-12-08": done()}});
        compare(Agenda.streak(read, day(9), day(9)), 2);
        compare(Agenda.streak(read, day(20), day(9)), 2);
        compare(Agenda.streak(read, day(9), day(10)), 0);
        compare(Agenda.streak(habit({timesPerWeek: 3, checkins: read.checkins}), day(9), day(9)), 0);
    }
    function test_days_off_do_not_break_the_streak() {
        const read = habit({weekdays: [1, 3], checkins: {"2026-12-02": done(), "2026-12-07": done()}});
        compare(Agenda.streak(read, day(9), day(9)), 2);
    }
    function test_a_day_lists_due_habits_and_any_with_a_record() {
        const mondays = habit({weekdays: [1], checkins: {"2026-12-09": done()}});
        compare(Agenda.habitsOn([mondays], day(9), day(9)).length, 1);
        compare(Agenda.habitsOn([mondays], day(8), day(9)).length, 0);
        compare(Agenda.habitsOn([mondays], day(7), day(9))[0].done, false);
    }
}
