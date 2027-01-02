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
        compare(English.parse("# palabras\na = no\n## Palabras nuevas\nargüir (/aɾˈɡwiɾ/) = alegar, e.g. Va a argüir.\n### Español de Argentina\nb = no").map(e => [e.word, e.ipa, e.parts[1]]),
            [["argüir", "/aɾˈɡwiɾ/", "argüir"]]);
        compare(English.parse("## Words\nto go = [v] ir\nto go on = [phr v] seguir, e.g. Go on!\nkey = a [phr v]").map(e => [e.word, e.kind, e.meaning]),
            [["to go", "word", "[v] ir"], ["to go on", "phrasal", "[phr v] seguir"], ["key", "word", "a [phr v]"]]);
        compare([English.pool(list, "phrasal").length, English.pool(list, "all").length], [2, 5]);
    }
    function test_the_word_in_its_example_data() {
        return [
            {tag: "same", word: "wobbly", example: "A bit wobbly.", parts: ["A bit ", "wobbly", "."]},
            {tag: "not inside another", word: "ape", example: "Paper apes", parts: ["Paper ", "apes", ""]},
            {tag: "inflected", word: "to brag", example: "Always bragging about", parts: ["Always ", "bragging", " about"]},
            {tag: "phrasal", word: "to swap out", example: "I swapped out it", parts: ["I ", "swapped out", " it"]},
            {tag: "split", word: "to swap out", example: "Swap the battery out now", parts: ["", "Swap the battery out", " now"]},
            {tag: "dots", word: "a.k.a", example: "Parker, a.k.a. Spider", parts: ["Parker, ", "a.k.a", ". Spider"]},
            {tag: "accents", word: "ser", example: "Será o ser", parts: ["Será o ", "ser", ""]},
            {tag: "absent", word: "aphorism", example: "Do not fix it", parts: ["Do not fix it", "", ""]},
            {tag: "marked", word: "to wind up", example: "very ==wound up==", parts: ["very ", "wound up", ""]},
            {tag: "marked in pieces", word: "to bring down", example: "It ==brought== it ==down==.", parts: ["It ", "brought", " it ", "down", "."]},
            {tag: "not marks", word: "x", example: "a == b == c ====", parts: ["a == b == c ====", "", ""]}
        ];
    }
    function test_the_word_in_its_example(row) { compare(English.parts(row), row.parts); }
    function test_what_is_shown_of_a_long_example_data() {
        const mind = "Sharp mind, picks up on all the cues, breaks down great arc-wide points with a single watch, and to ==top it all off==, she allows herself to really feel for them. Incredible.";
        return [
            {tag: "fits", most: 60, example: "He is ==here==. Now.", shown: "He is here. Now."},
            {tag: "its sentence", most: 40, example: "Now you die! You've just ==thrown it all away==! Dreams don't come true.", shown: "You've just thrown it all away!"},
            {tag: "its turn", most: 48, example: "No one can beat me when I'm not ==holding back==. | You're awfully confident.", shown: "No one can beat me when I'm not holding back."},
            {tag: "the last turn", most: 20, example: "Who are you really? | I am ==off==", shown: "I am off"},
            {tag: "without the note", most: 40, example: "She's gotten herself ==knocked up== (not a friendly way)", shown: "She's gotten herself knocked up"},
            {tag: "its clause and what follows", most: 60, example: mind, shown: "…and to top it all off, she allows herself to really feel…"},
            {tag: "one line", most: 34, example: mind, shown: "…and to top it all off, she…"},
            {tag: "its end", most: 40, example: "People who are unable to abandon anything will fail to ==bring about== any change.", shown: "…will fail to bring about any change."},
            {tag: "in pieces", most: 43, example: "How could you ==saddle== someone as frail ==with== such a hard schedule?", shown: "…you saddle someone as frail with such a…"},
            {tag: "no room for it", most: 5, example: "It was ==thrown away== then", shown: "…thrown away…"},
            {tag: "no word", most: 5, example: "It was nothing", shown: "It was nothing"}
        ];
    }
    function test_what_is_shown_of_a_long_example(row) {
        const parts = English.parts({word: "?", example: row.example}), shown = English.excerpt(parts, text => text.length <= row.most);
        compare(shown.join(""), row.shown);
        // The word is always there, whole.
        compare(shown.filter((part, i) => i % 2), parts.filter((part, i) => i % 2));
    }
    function test_lines() {
        const lines = (text, width) => English.lines(text, width, text => text.length);
        compare([lines("", 5), lines("one two", 7), lines("one two", 6), lines("one two three", 7), lines("extraordinary", 3)], [1, 1, 2, 2, 1]);
    }
    function test_wording() {
        const entry = {parts: ["a <b> & ", "hit", "."]};
        compare(English.sentence(entry, "#fff", true), "a &lt;b&gt; &amp; ______.");
        compare(English.sentence(entry, "#fff", false), 'a &lt;b&gt; &amp; <font color="#fff">hit</font>.');
        compare(English.brief("pista / indirecta", 36), "pista / indirecta");
        compare(English.brief("impávido (not intimidated or discouraged by difficulty)", 36), "impávido");
        compare(English.brief("uno muy muy largo / y otro muy muy largo", 36), "uno muy muy largo");
const line = text => text.length <= 38;
        compare(["impávido (not intimidated or discouraged by difficulty)", "ordenar deshaciéndose de lo que sobra", "comportamiento exagerado y afectado para llamar la atención"].map(m => English.long(m, line)), [false, false, true]);
        compare(English.brief("ordenar (lo que sobra)", line), "ordenar (lo que sobra)");
        compare(English.PERIODS.map(m => English.periodLabel(m, es)), ["Cada 15 min", "Cada 30 min", "Cada hora", "Cada 3 horas", "Cada día", "Solo a mano"]);
        // The styles that the card took in.
        compare(["review", "gap"].map(English.styleOf), ["card", "card"]);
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
    function test_a_card_of_the_review() {
        const entry = English.fromCard({id: "3f", kind: "phrasal", front: "to swap out", back: "cambiar", ipa: "/x/", example: "I swapped out it"});
        compare([entry.id, entry.word, entry.meaning, entry.parts[1]], ["3f", "to swap out", "cambiar", "swapped out"]);
        compare(English.fromCard({id: "4", kind: "phrasal", front: "to bring down", back: "b", example: "It brought it down", parts: ["It ", "brought", " it ", "down", ""]}).parts.length, 5);
        compare(English.fromCard({id: "1", kind: "word", front: "a", back: "b"}).example, "");
        compare(English.fromCard(null), null);
        compare([English.left({learning: 1, due: 2, new: 3, seen: 9}), English.left(null)], [6, 0]);
        compare([1, 2, 3, 4].map(r => English.ratingLabel(r, es)), ["Otra vez", "Difícil", "Bien", "Fácil"]);
        const wait = (minutes, days) => English.waitLabel({minutes: minutes, days: days}, es);
        compare([wait(5, 0), wait(0, 2), wait(0, 59), wait(0, 91), wait(0, 365), wait(0, 550)], ["5 min", "2 d", "59 d", "3 meses", "1 año", "1,5 años"]);
        const at = (day, hour) => new Date(2027, 2, day, hour).getTime(), wake = (from, to) => English.wakeLabel(to, from, es);
        compare(wake(at(1, 9), at(1, 9) + 90000), "Más palabras en 2 min");
        compare(wake(at(1, 9), at(1, 14)), "Más palabras en 5 h");
        compare(wake(at(1, 9), at(2, 4)), "Más palabras mañana");
        compare(wake(at(1, 9), at(4, 4)), "Más palabras en 3 días");
        compare(wake(at(2, 1), at(2, 4)), "Más palabras en 3 h");
        compare(wake(at(1, 9), null), "");
    }
    function test_the_face_of_the_card_data() {
        // mode, chosen, gapable, browsable
        return [
            {tag: "new", of: ["read", "", true, true], face: "read", tab: "card"},
            {tag: "new, back from the question", of: ["read", "card", true, true], face: "read", tab: "card"},
            {tag: "new, but known", of: ["read", "recall", true, false], face: "recall", tab: "recall"},
            {tag: "new, as a gap", of: ["read", "gap", true, false], face: "gap", tab: "gap"},
            {tag: "question", of: ["recall", "", true, true], face: "recall", tab: "recall"},
            {tag: "question, as a gap", of: ["recall", "gap", true, true], face: "gap", tab: "gap"},
            {tag: "gap", of: ["gap", "", true, true], face: "gap", tab: "gap"},
            {tag: "gap without the word in the example", of: ["gap", "", false, true], face: "recall", tab: "recall"},
            {tag: "gap, but the question", of: ["gap", "recall", true, true], face: "recall", tab: "recall"},
            {tag: "looking through while there is something", of: ["recall", "card", true, true], face: "browse", tab: "card"},
            {tag: "nothing to look through", of: ["recall", "card", true, false], face: "recall", tab: "recall"},
            {tag: "gap, with nothing to look through", of: ["gap", "card", true, false], face: "gap", tab: "gap"},
            {tag: "nothing pending", of: ["", "", false, true], face: "browse", tab: "card"},
            {tag: "nothing pending, asked for the review", of: ["", "recall", false, true], face: "done", tab: "recall"},
            {tag: "nothing at all", of: ["", "", false, false], face: "done", tab: "recall"}
        ];
    }
    function test_the_face_of_the_card(row) {
        compare(English.face(...row.of), row.face);
        compare(English.tabOf(row.face), row.tab);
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
        const s = English.restore({trail: ["a", 3, "b"], at: 9, since: "x", marks: {a: {level: 1, due: 5}}, day: {ids: "x"}});
        compare([s.trail, s.at, s.since, s.marks, s.day.ids], [["a", "b"], 1, 0, undefined, []]);
        compare(English.restore(JSON.parse(JSON.stringify(s))), s);
        compare(English.restore([]).trail, []);
    }
}
