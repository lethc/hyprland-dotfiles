import QtQuick
import QtTest
import "../../services/AppIndexLogic.js" as AppIndex

TestCase {
    name: "AppIndex"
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
    function test_only_letters_with_applications_in_order() {
        compare(AppIndex.letters(["zen", "7-Zip", "Ámbar", "Arte", "Dolphin"]), ["A", "D", "Z", "#"]);
        compare(AppIndex.letters(["Ark"]), ["A"]);
        compare(AppIndex.letters([]), []);
    }
}
