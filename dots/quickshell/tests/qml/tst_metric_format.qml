pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../core/MetricFormat.js" as Format

TestCase {
    name: "MetricFormat"
    function test_sizes_use_gib_from_one_gibibyte_and_mib_below() {
        compare(Format.size(0), "0.0 MiB");
        compare(Format.size(512 * 1048576), "512 MiB");
        compare(Format.size(1073741824), "1.0 GiB");
        compare(Format.size(88977666048), "82.9 GiB");
        compare(Format.size(2 * 1099511627776), "2.00 TiB");
        compare(Format.size(null), "—");
        compare(Format.size(-1), "—");
    }
    function test_free_disk_space_is_always_in_gib() {
        compare(Format.gib(88977666048), "82.9 GiB");
        compare(Format.gib(536870912), "0.5 GiB");
        compare(Format.gib(undefined), "—");
    }
    function test_percent_frequency_and_fraction_do_not_invent_values() {
        compare(Format.percent(37.6), "38%");
        compare(Format.percent(undefined), "—");
        compare(Format.ghz(3190000000), "3.19 GHz");
        compare(Format.ghz(0), "—");
        compare(Format.fraction(1, 4), 0.25);
        compare(Format.fraction(9, 4), 1);
        compare(Format.fraction(1, 0), -1);
        compare(Format.fraction(undefined, 4), -1);
    }
    function test_uptime_includes_days_only_when_needed() {
        compare(Format.uptime(5099), "1h 24m");
        compare(Format.uptime(90000 + 120), "1d 1h 2m");
        compare(Format.uptime(NaN), "—");
    }
    function test_usage_level_thresholds() {
        compare(Format.level(0.5), "normal");
        compare(Format.level(0.75), "warning");
        compare(Format.level(0.9), "critical");
        compare(Format.level(-1), "normal");
    }
}
