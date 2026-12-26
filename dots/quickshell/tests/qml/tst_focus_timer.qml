import QtQuick
import QtTest
import "../../services/FocusTimer.js" as Timer

TestCase {
    name: "FocusTimer"
    readonly property var lengths: Timer.lengths({})
    readonly property real t: 1800000000000
    function min(n) { return t + n * 60000; }

    function test_a_session_and_its_rest() {
        let s = Timer.start(Timer.idle(), lengths, t, {id: "a", title: "A"});
        compare([s.phase, s.round, s.task.id], ["work", 1, "a"]);
        compare(Timer.digits(Timer.remaining(s, t)), "25:00");
        compare(Timer.digits(Timer.remaining(s, min(6) + 40000)), "18:20");
        compare(Timer.advance(s, lengths, min(24)).ended.length, 0);
        let step = Timer.advance(s, lengths, min(25));
        compare(step.records, [{start: t, end: min(25), pause: 0, taskId: "a"}]);
        compare([step.state.phase, step.ended[0].phase], ["rest", "work"]);
        step = Timer.advance(step.state, lengths, min(30));
        compare([step.state.phase, step.state.round, step.records.length], ["idle", 2, 0]);
        compare(step.state.task.id, "a");
    }
    function test_pausing_moves_the_end() {
        let s = Timer.start(Timer.idle(), lengths, t);
        s = Timer.pause(s, min(10));
        compare(Timer.remaining(s, min(50)), 15 * 60000);
        compare(Timer.advance(s, lengths, min(50)).ended.length, 0);
        s = Timer.resume(s, min(20));
        const record = Timer.advance(s, lengths, min(35)).records[0];
        compare(record, {start: t, end: min(35), pause: 600, taskId: ""});
        compare(Timer.seconds(record), 1500);
        compare(Timer.resume(s, min(21)), s);
    }
    function test_skipping_and_stopping() {
        const s = Timer.start(Timer.idle(), lengths, t);
        compare(Timer.stop(s, min(3)).record, null);
        compare(Timer.stop(s, min(8)).record.end, min(8));
        // Paused, the time since does not count.
        compare(Timer.stop(Timer.pause(s, min(6)), min(30)).record.end, min(6));
        const step = Timer.next(s, lengths, min(8));
        compare([step.state.phase, step.record.end], ["rest", min(8)]);
        compare(Timer.next(step.state, lengths, min(9)).state.phase, "idle");
    }
    function test_the_fourth_rest_is_long_and_rounds_start_again() {
        let s = Object.assign(Timer.idle(4), {stoppedAt: t});
        s = Timer.start(s, lengths, min(1));
        s = Timer.next(s, lengths, min(26)).state;
        compare(s.length, 15 * 60000);
        compare(Timer.next(s, lengths, min(41)).state.round, 1);
        compare(Timer.start(Timer.idle(3, null, t), lengths, min(60)).round, 3);
        compare(Timer.start(Timer.idle(3, null, t), lengths, min(121)).round, 1);
    }
    function test_what_ended_while_the_shell_was_away() {
        const step = Timer.advance(Timer.start(Timer.idle(), lengths, t), lengths, min(300));
        compare(step.ended.map(e => e.at), [min(25), min(30)]);
        compare(step.records.length, 1);
        compare(step.state.phase, "idle");
    }
    function test_only_sound_values_are_used() {
        compare(Timer.lengths({work: 50, rest: -1, long: "x", rounds: 2}), {work: 50, rest: 5, long: 15, rounds: 2});
        compare(Timer.restore({phase: "work"}).phase, "idle");
        const s = Timer.start(Timer.idle(), lengths, t);
        compare(Timer.restore(JSON.parse(JSON.stringify(s))).endsAt, s.endsAt);
        compare([Timer.total(0), Timer.total(3000), Timer.total(3600), Timer.total(5400)], ["0 min", "50 min", "1 h", "1 h 30 min"]);
    }
}
