import QtQuick
import QtTest
import "../../modules/tasks/TaskTime.js" as TaskTime

TestCase {
    name: "TaskTime"

    function test_twelve_hour_forms() {
        compare(TaskTime.parse("8:00AM"), "08:00");
        compare(TaskTime.parse("8:00PM"), "20:00");
        compare(TaskTime.parse("8 pm"), "20:00");
        compare(TaskTime.parse("8:30 p.m."), "20:30");
        compare(TaskTime.parse("12 AM"), "00:00");
        compare(TaskTime.parse("12:15pm"), "12:15");
        compare(TaskTime.parse(" 7a "), "07:00");
    }
    function test_twenty_four_hour_and_empty() {
        compare(TaskTime.parse("20:00"), "20:00");
        compare(TaskTime.parse("8:05"), "08:05");
        compare(TaskTime.parse(""), "");
    }
    function test_invalid() {
        for (const bad of ["25:00", "13pm", "0am", "8", "8:60pm", "ocho", "8:5pm"])
            compare(TaskTime.parse(bad), null, bad);
    }
}
