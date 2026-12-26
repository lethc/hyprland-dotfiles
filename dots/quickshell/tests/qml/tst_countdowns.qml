import QtQuick
import QtTest
import "../../services/Countdowns.js" as Countdowns

TestCase {
    name: "Countdowns"
    QtObject {
        id: spanish
        property var locale: Qt.locale("es_PE")
        function tr(es, en) { return es; }
    }
    function item(days, date, extra) {
        return Object.assign({id: "x", name: "X", color: "#92D0FF", icon: "", date: date, days: days, progress: .5}, extra || {});
    }
    function test_wording() {
        const one = item(1, "2026-12-26"), far = item(2930, "2035-01-02"), now = item(0, "2026-12-25"), past = item(-3, "2026-12-22");
        compare(Countdowns.count(one, spanish), "1");
        compare(Countdowns.count(now, spanish), "Hoy");
        compare(Countdowns.count(past, spanish), "3");
        compare(Countdowns.remaining(one, spanish), "1 día");
        compare(Countdowns.remaining(past, spanish), "hace 3 días");
        verify(/^día · s[aá]b,? 26 dic$/.test(Countdowns.caption(one, spanish)), Countdowns.caption(one, spanish));
        verify(Countdowns.caption(past, spanish).startsWith("días desde el "));
        verify(Countdowns.dayText(far, spanish, false).endsWith("2035"));
        verify(Countdowns.dayText(one, spanish, true).endsWith(" 26 de diciembre"));
        verify(Countdowns.dayText(far, spanish, true).endsWith("2 de enero de 2035"));
    }
    function test_position_keeps_the_corner() {
        compare(Countdowns.place(1, 200, 1000), 784);
        compare(Countdowns.place(1, 500, 1000), 484);
        compare(Countdowns.place(0, 200, 1000), 16);
        compare(Countdowns.shareOf(784, 200, 1000), 1);
        compare(Countdowns.place(.5, 1200, 1000), 0);
        compare(Countdowns.positionOf([.2, 3]), [1, 0]);
        compare(Countdowns.positionOf("x"), [1, 0]);
        compare(Countdowns.styleOf("nope"), "list");
        compare(Countdowns.sizeOf("toString"), "normal");
    }
    function contrast(a, b) {
        const x = Countdowns.luminance(Countdowns.rgb(a)), y = Countdowns.luminance(Countdowns.rgb(b));
        return (Math.max(x, y) + .05) / (Math.min(x, y) + .05);
    }
    function test_colours_stay_readable() {
        for (const color of ["#92D0FF", "#F796A7", "#A0EFED", "#FEE068", "#4D8CF5", "#101010", "#ffffff", "#FF0000", "#808080"]) {
            verify(contrast(Countdowns.ink({color: color}, true, ""), "#ffffff") >= 4.5, "light " + color);
            verify(contrast(Countdowns.ink({color: color}, false, ""), "#1c1c1c") >= 4.5, "dark " + color);
            verify(contrast(Countdowns.tileInk(color), color) >= 3, "tile " + color + " " + contrast(Countdowns.tileInk(color), color));
        }
        compare(Countdowns.ink({color: ""}, true, "blue"), "blue");
    }
    function test_icons() {
        compare(Countdowns.icon({icon: "countdown_new_year_day"}), "celebration");
        compare(Countdowns.icon({icon: "countdown_flag"}), "flag");
        compare(Countdowns.icon({icon: "countdown_lixia"}), "sunny");
        compare(Countdowns.icon({icon: "countdown_countdown"}), "hourglass_top");
        compare(Countdowns.icon(null), "hourglass_top");
    }
}
