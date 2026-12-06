pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/EmojiLogic.js" as Emoji
import "../../services/UniversalSearchLogic.js" as Search

TestCase {
    name: "EmojiLogic"
    readonly property var data: Emoji.prepare({
        groups: [{id: "a", es: "A", en: "A"}, {id: "b", es: "B", en: "B"}],
        emojis: [
            {e: "😀", n: "grinning face", k: ["happy", "smile"], es: ["cara", "feliz", "sonrisa"], g: 0},
            {e: "❤️", n: "red heart", k: ["love"], es: ["corazón", "rojo"], g: 0},
            {e: "🐱", n: "cat face", k: ["pet"], es: ["gato", "cara"], g: 1},
            {e: "👍", n: "thumbs up", k: ["+1", "like"], es: ["pulgar", "arriba"], g: 1,
                t: ["👍🏻", "👍🏼", "👍🏽", "👍🏾", "👍🏿"]}
        ]
    })

    function glyphs(list) { return list.map(entry => entry.e); }

    function test_search_ignores_accents_and_case_in_both_languages() {
        compare(glyphs(Emoji.search(data.emojis, "CORAZON")), ["❤️"]);
        compare(glyphs(Emoji.search(data.emojis, "heart")), ["❤️"]);
        compare(glyphs(Emoji.search(data.emojis, "pulgar")), ["👍"]);
    }
    function test_every_word_must_match() {
        compare(glyphs(Emoji.search(data.emojis, "cara gato")), ["🐱"]);
        compare(glyphs(Emoji.search(data.emojis, "cara perro")), []);
    }
    function test_exact_words_rank_before_prefixes_and_substrings_then_keep_order() {
        compare(glyphs(Emoji.search(data.emojis, "cara")), ["😀", "🐱"]);
        compare(glyphs(Emoji.search(data.emojis, "ca")), ["😀", "🐱"]);
        // "up" is an exact word of thumbs up, only a prefix inside nothing else.
        compare(glyphs(Emoji.search(data.emojis, "up")), ["👍"]);
        compare(glyphs(Emoji.search(data.emojis, "eart")), ["❤️"]);
    }
    function test_empty_query_returns_everything_in_picker_order() {
        compare(glyphs(Emoji.search(data.emojis, "  ")), ["😀", "❤️", "🐱", "👍"]);
    }
    function test_groups() {
        compare(glyphs(Emoji.inGroup(data.emojis, 1)), ["🐱", "👍"]);
    }
    function test_skin_tone_only_where_the_emoji_has_tones() {
        compare(Emoji.withSkin(data.emojis[3], 0), "👍");
        compare(Emoji.withSkin(data.emojis[3], 3), "👍🏽");
        compare(Emoji.withSkin(data.emojis[0], 3), "😀");
        compare(Emoji.withSkin(data.emojis[3], 9), "👍");
    }
    function test_titles_follow_the_interface_language() {
        compare(Emoji.title(data.emojis[0], false), "Cara, feliz, sonrisa");
        compare(Emoji.title(data.emojis[0], true), "Grinning face");
        compare(Emoji.subtitle(data.emojis[0], true), "cara, feliz, sonrisa");
        compare(Emoji.subtitle(data.emojis[0], false), "grinning face, happy, smile");
    }
    function test_recents_are_unique_newest_first_and_limited() {
        let recents = [];
        for (const e of ["a", "b", "c", "a"]) recents = Emoji.pushRecent(recents, e, 3);
        compare(recents, ["a", "c", "b"]);
        compare(Emoji.pushRecent(["a", "b", "c"], "d", 3), ["d", "a", "b"]);
        compare(glyphs(Emoji.recentEntries(data.emojis, ["👍", "x", "😀"])), ["👍", "😀"]);
    }
    function test_search_modes_open_the_emoji_picker() {
        compare(Search.modePrefix("@emoji gato").mode, "emoji");
        compare(Search.modePrefix("@emoji gato").query, "gato");
        compare(Search.keywordMode("emoji ").mode, "emoji");
        compare(Search.keywordMode("Emojis cora").query, "cora");
        compare(Search.keywordMode("emojis"), null);
        compare(Search.keywordMode("tema ").mode, "style");
        verify(Search.modes(false).some(mode => mode.id === "emoji"));
    }
}
