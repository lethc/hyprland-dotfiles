pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/MetricHistory.js" as History
TestCase {
    name: "MetricHistory"
    function test_keeps_last_two_minutes() {
        let values = [];
        for (let i = 0; i < 70; i++) values = History.append(values, i);
        compare(values.length, 60);
        compare(values[0], 10);
        compare(values[59], 69);
    }
    function test_unavailable_readings_remain_gaps() {
        for (const value of [null, undefined, NaN, Infinity, "—", "50"]) {
            const samples = History.append([25], value);
            compare(samples[0], 25);
            compare(samples[1], null);
        }
        compare(History.append([], 0)[0], 0);
    }
    function test_clamps_and_does_not_mutate_old_snapshot() {
        const original = [12, 20];
        compare(History.append(original, -4)[2], 0);
        compare(History.append(original, 115)[2], 100);
        compare(original.length, 2);
        compare(original[1], 20);
    }
}
