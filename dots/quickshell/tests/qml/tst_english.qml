import QtQuick
import QtTest
import "../../services/English.js" as English

TestCase {
    name: "English"
    readonly property var es: ({tr: (es, en) => es})
    readonly property string notes: "---\nid: \"English Words\"\n---\n# English Words\nintro = no\n## Single Words\n"
        + "wobbly (/ˈwɒb.əl.i/) = tambaleante / inestable, e.g. This table is a bit wobbly.\nempty = \nnigh = cerca\n"
        + "undaunted (/ʌnˈdɔːn.tɪd/) = impávido (not intimidated or discouraged by difficulty), e.g. Undaunted by the rain, they kept climbing.\nWobbly = again\n\n"
        + "## Phrasal Verbs\nto swap out (/tə ˌswɒp ˈaʊt/) = cambiar, e.g. I swapped out the old battery.\nto pull up a ... = acercar, e.g. Pull up a chair.\n## Phrase\nI'll take it = no\n"
    readonly property real t: 1800000000000

    function zero() { return 0; }
    function words(count) {
        let text = "## Words\n";
        for (let i = 0; i < count; ++i) text += "w" + i + "x = m, e.g. w" + i + "x\n";
        return English.parse(text);
    }
    function test_reading_the_notes() {
        const list = English.parse(notes);
        compare(list.map(e => e.word), ["wobbly", "nigh", "undaunted", "to swap out", "to pull up a ..."]);
        compare(list.map(e => e.kind), ["word", "word", "word", "phrasal", "phrasal"]);
        compare([list[0].ipa, list[0].meaning, list[0].example], ["/ˈwɒb.əl.i/", "tambaleante / inestable", "This table is a bit wobbly."]);
        compare([list[1].ipa, list[1].meaning, list[1].example], ["", "cerca", ""]);
        compare(English.parse(""), []);
        compare(English.pool(list, "phrasal", "card").length, 2);
        compare(English.pool(list, "word", "gap").map(e => e.word), ["wobbly", "undaunted"]);
    }
    function test_the_word_in_its_example_data() {
        return [
            {tag: "same", word: "wobbly", example: "A bit wobbly.", parts: ["A bit ", "wobbly", "."]},
            {tag: "not inside another", word: "ape", example: "Paper apes", parts: ["Paper ", "apes", ""]},
            {tag: "inflected", word: "to brag", example: "Always bragging about", parts: ["Always ", "bragging", " about"]},
            {tag: "phrasal", word: "to swap out", example: "I swapped out it", parts: ["I ", "swapped out", " it"]},
            {tag: "split", word: "to swap out", example: "Swap the battery out now", parts: ["", "Swap the battery out", " now"]},
            {tag: "dots", word: "a.k.a", example: "Parker, a.k.a. Spider", parts: ["Parker, ", "a.k.a", ". Spider"]},
            {tag: "absent", word: "aphorism", example: "Do not fix it", parts: ["Do not fix it", "", ""]}
        ];
    }
    function test_the_word_in_its_example(row) { compare(English.parts(row), row.parts); }
    function test_wording() {
        const entry = {parts: ["a <b> & ", "hit", "."]};
        compare(English.sentence(entry, "#fff", true), "a &lt;b&gt; &amp; ______.");
        compare(English.sentence(entry, "#fff", false), 'a &lt;b&gt; &amp; <font color="#fff">hit</font>.');
        compare(English.brief("pista / indirecta", 36), "pista / indirecta");
        compare(English.brief("impávido (not intimidated or discouraged by difficulty)", 36), "impávido");
        compare(English.brief("uno muy muy largo / y otro muy muy largo", 36), "uno muy muy largo");
        compare(English.PERIODS.map(m => English.periodLabel(m, es)), ["Cada 15 min", "Cada 30 min", "Cada hora", "Cada 3 horas", "Cada día", "Solo a mano"]);
        compare([English.styleOf("x"), English.groupOf(null), English.periodOf(7), English.periodOf(0)], ["card", "all", 60, 0]);
    }
    function test_no_word_comes_back_until_all_have_appeared() {
        const list = words(5);
        let state = English.restore(null), seen = [];
        for (let i = 0; i < 5; ++i) {
            state = English.turn(state, list, 1, t, Math.random);
            seen.push(state.trail[state.at]);
        }
        compare(seen.slice().sort(), list.map(e => e.id));
        state = English.turn(state, list, 1, t, zero);
        verify(state.trail[state.at] !== seen[4]);
        compare(state.trail.length, 2);
        // Back and forth is the same way.
        state = English.turn(state, list, -1, t, zero);
        compare(state.trail[state.at], seen[4]);
        compare(English.turn(state, list, -1, t, zero).at, 0);
        compare(English.turn(state, [], 1, t, zero), state);
        const one = English.turn(English.turn(English.restore(null), words(1), 1, t, zero), words(1), 1, t, zero);
        compare(one.trail, ["w0x"]);
    }
    function test_the_word_changes_when_its_time_is_over() {
        const list = words(4), at = (state, minutes) => English.settle(state, list, "card", 60, t + minutes * 60000, "d", zero);
        const first = at(English.restore(null), 0);
        compare(first.trail, ["w0x"]);
        compare(at(first, 59), first);
        compare(at(first, 60).trail, ["w0x", "w1x"]);
        compare(English.settle(first, list, "card", 0, t * 2, "d", zero), first);
        // One that left the notes gives way, and a clock that went back does not hold it for long.
        compare(English.settle(first, list.slice(1), "card", 60, t, "d", zero).trail, ["w0x", "w1x"]);
        compare(at(first, -500).since, t - 500 * 60000);
    }
    function test_the_missed_ones_come_back_sooner() {
        const list = words(3);
        let s = English.settle(English.restore(null), list, "review", 60, t, "d", zero);
        compare(s.card, "w0x");
        s = English.mark(s, list, false, t, "d", zero);
        compare([s.card, s.marks.w0x.level], ["w1x", 0]);
        s = English.mark(s, list, true, t + 60000, "d", zero);
        compare(s.card, "w2x");
        // Two minutes later the missed one is due, before anything new.
        s = English.mark(s, list, true, t + 130000, "d", zero);
        compare(s.card, "w0x");
        compare([English.reviewed(s, "d"), English.reviewed(s, "e")], [3, 0]);
        s = English.mark(s, list, true, t + 140000, "d", zero);
        s = English.mark(Object.assign({}, s, {card: "w0x"}), list, true, t + 86400000 * 2, "e", zero);
        compare([s.marks.w0x.level, s.marks.w0x.due], [2, t + 86400000 * 5]);
        compare(English.reviewed(s, "e"), 1);
        compare(English.mark(English.restore(null), words(1), true, t, "d", zero).card, "");
    }
    function test_the_words_of_the_day() {
        const list = words(7);
        let s = English.settle(English.restore(null), list, "list", 60, t, "1", zero);
        compare(s.day.ids, ["w0x", "w1x", "w2x"]);
        compare(English.settle(s, list, "list", 60, t * 2, "1", zero), s);
        // Only the one that left the notes is replaced.
        compare(English.settle(s, list.slice(1), "list", 60, t, "1", zero).day.ids, ["w1x", "w2x", "w3x"]);
        s = English.settle(s, list, "list", 60, t, "2", zero);
        compare(s.day.ids, ["w3x", "w4x", "w5x"]);
        s = English.daily(s, list, "2", true, zero);
        compare(s.day.ids[0], "w6x");
        compare(s.day.ids.filter((id, i, all) => all.indexOf(id) === i).length, 3);
        compare(English.daily(English.restore(null), words(2), "1", false, zero).day.ids.length, 2);
    }
    function test_only_sound_state_is_used() {
        const s = English.restore({trail: ["a", 3, "b"], at: 9, since: "x", marks: {a: {level: 1, due: 5}, b: {level: "1"}, c: null}, day: {ids: "x"}, done: 4});
        compare([s.trail, s.at, s.since, Object.keys(s.marks), s.day.ids, s.done.count], [["a", "b"], 1, 0, ["a"], [], 0]);
        compare(English.restore(JSON.parse(JSON.stringify(s))), s);
        compare(English.restore([]).trail, []);
    }
}
