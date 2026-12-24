pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/ScreenRecorderLogic.js" as Recorder
import "../../core/ControlLayout.js" as Controls

TestCase {
    name: "ScreenRecorder"
    function test_the_time() {
        compare(["0", "59", "61", "3600", "3725"].map(s => Recorder.clock(Number(s))), ["0:00", "0:59", "1:01", "1:00:00", "1:02:05"]);
        compare(Recorder.elapsed({phase: "recording", before: 10, since: 100}, 105900), 15);
        compare(Recorder.elapsed({phase: "paused", before: 10.7, since: 100}, 999000), 10);
        compare(Recorder.elapsed({phase: "recording", before: 0, since: 100}, 99000), 0);
    }
    function test_any_state_file() {
        for (const text of ["", "{", "null", "[]", '{"phase":"dancing","last":3}'])
            compare(Recorder.read(text).phase + Recorder.read(text).last, "idle");
        const state = Recorder.read('{"phase":"paused","before":4.5,"area":true,"output":"eDP-1"}');
        compare([state.phase, state.before, state.area, state.output, state.sound], ["paused", 4.5, true, "eDP-1", false]);
    }
    function test_the_options() {
        compare(Recorder.options(""), {area: false, sound: true, microphone: false, cursor: true, keys: false, clicks: false});
        const saved = Recorder.options('{"area":true,"sound":false,"microphone":true,"cursor":false,"keys":true}');
        compare(Recorder.startArguments(saved, "eDP-1", "#fff", true), ["start", "--output", "eDP-1", "--colour", "#fff", "--area", "--microphone", "--keys", "--english"]);
    }
    function test_it_goes_before_the_updates_in_a_saved_bar() {
        const ids = ["cpu", "record", "updates", "volume"];
        compare(Controls.order({barOrder: ["volume", "cpu", "updates"]}, ids, "bar"), ["volume", "cpu", "record", "updates"]);
        compare(Controls.order({barOrder: ["record", "cpu", "updates", "volume"]}, ids, "bar"), ["record", "cpu", "updates", "volume"]);
    }
}
