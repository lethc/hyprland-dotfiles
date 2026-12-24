import QtQuick
import QtTest
import "../../services/AppIndexLogic.js" as AppIndex

TestCase {
    name: "AppIndex"
    readonly property var all: AppIndex.letters(["Ark"])
    function test_letters_ignore_case_and_accents() {
        compare(AppIndex.letter("foot"), "F");
        compare(AppIndex.letter("Ñandú"), "N");
        compare(AppIndex.letter(" Ámbar"), "A");
        for (const other of ["7-Zip", "@app", "Яндекс", "", undefined])
            compare(AppIndex.letter(other), "#");
    }
    function test_names_of_a_letter_stay_together_and_symbols_go_last() {
        const names = ["zen", "7-Zip", "Ámbar", "Foot", "Arte", "firefox", "Audacity", "alacritty"];
        const apps = names.map(name => ({name: name}));
        compare(AppIndex.sorted(apps).map(app => app.name), ["alacritty", "Ámbar", "Arte", "Audacity", "firefox", "Foot", "zen", "7-Zip"]);
        compare(apps[0].name, "zen"); // The shared list is not reordered.
    }
    function test_the_symbol_group_only_when_needed() {
        compare(AppIndex.letters(["Ark"]).length, 26);
        compare(AppIndex.letters(["Ark", "7-Zip"]).slice(-1), ["#"]);
    }
    function test_an_empty_letter_goes_to_the_nearest() {
        const found = AppIndex.present(["Ark", "Dolphin", "Dino"]);
        compare(found.D, 2);
        compare(AppIndex.nearest(all, found, "B"), "D");
        compare(AppIndex.nearest(all, found, "Z"), "D");
        compare(AppIndex.nearest(all, {}, "B"), "");
    }
    function test_steps_skip_empty_letters_and_stop_at_the_ends() {
        const found = AppIndex.present(["Ark", "Dolphin", "Zen"]);
        compare(AppIndex.step(all, found, "A", 1), "D");
        compare(AppIndex.step(all, found, "Z", 1), "Z");
        compare(AppIndex.step(all, found, "D", -5), "A");
        compare(AppIndex.step(all, found, "", 1), "A");
    }
}
