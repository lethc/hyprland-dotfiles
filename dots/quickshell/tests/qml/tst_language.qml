import QtQuick
import QtTest
import "../../core/LanguageLogic.js" as Logic

TestCase {
    name: "InterfaceLanguage"
    when: windowShown
    function test_live_strings_and_locale() {
        compare(Logic.text("es", "Ajustes rápidos"), "Ajustes rápidos");
        compare(Logic.text("en_GB", "Ajustes rápidos"), "Quick settings");
        compare(Qt.locale(Logic.localeName("en_GB")).name, "en_GB");
        compare(Logic.text("en_GB", "My application / private window title"), "My application / private window title");
        compare(Logic.environment("en_GB").LANG, "en_GB.UTF-8");
        compare(Logic.environment("en_GB").LC_ALL, "");
        compare(Logic.environment("es").LANGUAGE, "es_ES:es:en_GB:en");
    }
}
