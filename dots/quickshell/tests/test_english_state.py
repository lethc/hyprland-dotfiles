"""The vocabulary service: the note it reads, what it keeps and when it changes the word."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests.test_desktop_monitors import MODULES, ROOT, RUNNER

FILE_VIEW = '''property string path;property bool blockLoading;property bool printErrors;property bool watchChanges;property string saved:"";property int reloads:0;
signal loaded();signal loadFailed(var failure);signal saveFailed();signal fileChanged();
function text(){return saved}function setText(v){saved=v}function reload(){++reloads}'''

COLLECTOR = 'property string text;signal streamFinished();function give(t){text=t;streamFinished()}'

TEST = r'''import QtQuick
import QtTest
import "services"
TestCase {
    id: test
    name: "EnglishState"
    property var service: null
    property var note: null
    property var storage: null
    property var cards: null
    readonly property var worker: Array.from(cards.data).find(item => item.command !== undefined)
    readonly property string notes: "## Single Words\na = 1, e.g. a\nb = 2, e.g. b\nc = 3, e.g. nothing\n## Phrasal Verbs\nto d up = 4, e.g. d up\n"
    Component { id: maker; EnglishState {} }

    function init() {
        service = maker.createObject(test);
        const files = Array.from(service.data).filter(item => item.reloads !== undefined);
        storage = files.find(item => item.path.endsWith("english.json"));
        note = files.find(item => item !== storage);
        cards = Array.from(service.data).find(item => item.reply !== undefined);
    }
    function cleanup() { service.destroy(); }
    function start(text) {
        storage.loadFailed(2);
        service.wanted = true;
        note.saved = text ?? notes;
        note.loaded();
    }
    function test_the_note_is_only_read_while_the_widget_is_wanted() {
        compare(note.path, "");
        storage.loadFailed(2);
        service.wanted = true;
        compare(note.path, "/home/me/Home/English Words.md");
        compare(service.shownFile, "~/Home/English Words.md");
        service.options = {file: "~/other.md"};
        compare(note.path, "/home/me/other.md");
        compare(service.message, "");
    }
    function test_a_word_and_the_next() {
        service.options = {style: "compact"};
        start();
        compare(service.words.length, 4);
        const first = service.word.id;
        compare(JSON.parse(storage.saved).notes["/home/me/Home/English Words.md"].trail, [first]);
        service.revealed = true;
        service.turn(1);
        verify(service.word.id !== first && !service.revealed);
        service.turn(-1);
        compare(service.word.id, first);
        // Saved notes are read again, and never written.
        note.fileChanged();
        compare(note.reloads, 1);
        note.saved = "## Words\nz = 9";
        note.loaded();
        compare(service.word.id, "z");
        compare(note.saved, "## Words\nz = 9");
    }
    function test_styles_and_groups() {
        service.options = {style: "compact", group: "word"};
        start();
        compare(service.words.map(e => e.id), ["a", "b", "c"]);
        verify(["a", "b", "c"].includes(service.word.id));
        service.options = {style: "list"};
        compare(service.daily.length, 3);
        service.turn(-1);
        compare(service.open, 2);
        service.turn(1);
        compare(service.open, 0);
        const before = service.daily.map(e => e.id);
        service.renew();
        verify(!before.includes(service.daily[0].id));
    }
    // What the program was asked, without what is always there.
    function asked() {
        verify(worker.running);
        const words = worker.command.slice(4), at = words.indexOf("--json");
        compare(words.slice(at, at + 3), ["--json", "--list", "/home/me/Home/English Words.md"]);
        return words.slice(0, at).concat(words.slice(at + 3)).join(" ");
    }
    function reply(id, more) {
        const card = id ? {id: id, kind: "word", front: id + "!", back: "m", ipa: "", example: ""} : null;
        worker.stdout.give(JSON.stringify(Object.assign({card: card, choices: [], counts: {learning: 0, due: 0, new: 1}, wake: null}, more)));
        worker.running = false;
        worker.exited(0, 0);
        wait(1);
    }
    function test_review() {
        service.options = {style: "compact", group: "word"};
        start();
        // The other styles only want to know which languages there are.
        compare(asked(), "next --extra 0 --kind word");
        reply("o");
        compare(service.face, "");
        service.options = {style: "card", group: "word"};
        cards.reply = null;
        compare(service.word, null);
        // The words of the trail are for the other styles.
        const trail = storage.saved;
        reply("x");
        compare([service.word.id, service.word.word, service.review.counts.new], ["x", "x!", 1]);
        service.turn(1);
        verify(!worker.running);
        service.revealed = true;
        service.mark(3);
        compare(asked(), "review x 3 --extra 0 --kind word");
        // A second click does not answer the next card.
        service.mark(3);
        reply("y");
        verify(!worker.running && !service.revealed);
        compare(service.word.id, "y");
        // The note changed while the program was working: it is asked again.
        service.undo();
        compare(asked(), "undo --extra 0 --kind word");
        note.loaded();
        reply("x");
        compare(asked(), "next --extra 0 --kind word");
        reply("x");
        service.setNew(10);
        compare(asked(), "set new 10 --extra 0 --kind word");
        reply("");
        compare(service.word, null);
        service.more();
        compare(asked(), "next --extra 5 --kind word");
        reply("");
        compare(storage.saved, trail);
    }
    readonly property var known: ["p", "q", "r"].map(id => ({id: id, kind: "word", front: id, back: "m"}))
    function test_a_word_from_the_first_time_to_the_gap() {
        start();
        reply("x", {mode: "read", card: {id: "x", kind: "word", front: "hint", back: "m", example: "Give me a hint."}});
        compare([service.face, service.word.word], ["read", "hint"]);
        // It only leaves when it is read.
        service.turn(1);
        compare(service.word.word, "hint");
        service.choose("recall");
        compare(service.face, "recall");
        service.revealed = true;
        service.choose("card");
        compare([service.face, service.revealed], ["read", false]);
        service.markRead();
        compare(asked(), "read x --extra 0");
        service.markRead();
        reply("y", {mode: "gap", browse: known, card: {id: "y", kind: "word", front: "hue", back: "m", example: "An orange hue."}});
        compare([service.face, service.word.word], ["gap", "hue"]);
        service.choose("recall");
        compare(service.face, "recall");
        service.mark(3);
        // What was chosen was for that word.
        reply("z", {mode: "gap", card: {id: "z", kind: "word", front: "hint", back: "m", example: "Give me a hint."}});
        compare([service.face, service.chosen], ["gap", ""]);
        service.mark(3);
        reply("w", {mode: "gap"});
        compare(service.face, "recall");
    }
    function test_looking_through_the_known_ones() {
        start();
        const now = Date.now();
        reply("x", {mode: "recall", browse: known, wake: null});
        service.choose("card");
        // First the one being asked, and then the others.
        compare([service.face, service.word.word], ["browse", "x!"]);
        service.turn(1);
        service.renew();
        service.turn(1);
        compare(service.word.word, "r");
        service.turn(1);
        compare(service.word.word, "x!");
        service.turn(-1);
        compare(service.word.word, "r");
        service.choose("card");
        compare(service.word.word, "x!");
        service.turn(-1);
        // The review is not forgotten behind it.
        service.tick(now + 60000);
        compare(service.face, "browse");
        service.tick(now + 11 * 60000);
        compare([service.face, service.word.id], ["recall", "x"]);
        // Also with no other to look through.
        reply("x", {mode: "recall"});
        service.choose("card");
        compare([service.face, service.known.length], ["browse", 1]);
        service.turn(1);
        compare(service.word.word, "x!");
        service.choose("");
        compare(service.face, "recall");
        service.mark(3);
        reply("", {browse: known, wake: now + 1e9});
        service.turn(-1);
        compare([service.face, service.word.word], ["browse", "r"]);
        // They change by themselves only when it is time.
        service.tick(Date.now() + 1000);
        compare(service.word.word, "r");
        service.tick(Date.now() + 62 * 60000);
        compare(service.word.word, "p");
        service.choose("recall");
        compare([service.face, service.word], ["done", null]);
    }
    readonly property var both: [["English", "/home/me/Home/English Words.md", 2], ["Español", "/home/me/Home/Es.md", 5]]
        .map(row => ({name: row[0], path: row[1], counts: {learning: 0, due: 0, new: row[2]}}))
    function test_from_one_language_to_another() {
        service.options = {group: "word"};
        start();
        reply("x", {mode: "recall", lists: both.slice(0, 1)});
        compare([service.lists.length, service.list], [0, ""]);
        cards.refresh();
        reply("x", {mode: "recall", lists: both, browse: known});
        // What is left of the one in use is what its card says.
        compare([service.list, service.lists.map(l => l.left)], ["English", [1, 5]]);
        service.choose("card");
        service.turn(1);
        service.options = {group: "word", file: service.lists[1].file};
        compare([service.list, note.path, service.chosen], ["Español", "/home/me/Home/Es.md", ""]);
        // The card in sight waits for the other, and cannot be answered.
        compare(service.word.id, "x");
        compare(worker.command.slice(4, 8), ["next", "--json", "--list", "/home/me/Home/Es.md"]);
        service.mark(3);
        note.saved = "## Palabras nuevas\nescampar = dejar de llover, e.g. Va a escampar.";
        note.loaded();
        compare([service.group, service.mixed, service.words.length], ["all", false, 1]);
        reply("e", {mode: "read", lists: both});
        compare([service.word.id, service.face], ["e", "read"]);
        // An answer for a note that is no longer the chosen one is not shown.
        cards.refresh();
        service.options = {};
        reply("late");
        compare(service.word.id, "e");
        verify(worker.running);
        compare(worker.command[7], "/home/me/Home/English Words.md");
        worker.stdout.give('{"error":"no"}');
        verify(service.alone);
        compare(service.review, null);
    }
    function test_each_language_goes_on_where_it_was() {
        service.options = {style: "list"};
        start();
        const english = service.daily.map(e => e.id);
        service.open = 1;
        service.options = {style: "list", file: "~/Es.md"};
        note.saved = "## Palabras\np = 1\nq = 2\nr = 3\ns = 4";
        note.loaded();
        const other = service.daily.map(e => e.id);
        compare([other.length, service.open], [3, 0]);
        verify(!other.includes(english[0]));
        service.options = {style: "list"};
        note.saved = notes;
        note.loaded();
        compare(service.daily.map(e => e.id), english);
        compare(Object.keys(JSON.parse(storage.saved).notes), ["/home/me/Home/English Words.md", "/home/me/Es.md"]);
    }
    function test_an_order_that_fails_does_not_take_the_card_away() {
        start();
        reply("x", {mode: "recall"});
        service.undo();
        worker.stdout.give('{"error":"nothing to undo"}');
        worker.running = false;
        worker.exited(0, 0);
        wait(1);
        compare([service.face, service.reviewError], ["recall", ""]);
        compare(asked(), "next --extra 0");
        reply("x", {mode: "recall"});
        verify(!worker.running);
    }
    function test_review_looks_again_when_there_may_be_something() {
        start();
        const now = Date.now();
        reply("", {wake: now + 90000});
        cards.check(now + 60000);
        verify(!worker.running);
        cards.check(now + 91000);
        compare(asked(), "next --extra 0");
        reply("x");
        // Something studied on the phone, but never under an answer in sight.
        service.revealed = true;
        cards.check(now + 6 * 60000);
        verify(!worker.running);
        service.revealed = false;
        cards.check(now + 6 * 60000);
        verify(worker.running);
        reply("x");
        service.wanted = false;
        cards.check(now + 60 * 60000);
        verify(!worker.running);
    }
    function test_without_the_program_there_are_still_words() {
        start();
        compare(service.word, null);
        worker.stdout.give('{"missing":true}');
        verify(service.alone && service.reviewError.startsWith("The flashcards program is missing"));
        compare([service.face, service.message], ["browse", ""]);
        const first = service.word.id;
        service.turn(1);
        verify(service.word.id !== first);
        service.turn(-1);
        compare(service.word.id, first);
        service.choose("recall");
        compare([service.face, service.word], ["done", null]);
        worker.stdout.give('{"error":"no"}');
        compare(service.reviewError, "no");
        worker.stdout.give("");
        verify(service.reviewError.length > 0);
        reply("x", {mode: "recall"});
        compare([service.reviewError, service.alone, service.face], ["", false, "recall"]);
    }
    function test_it_goes_on_after_a_restart() {
        service.options = {style: "compact"};
        storage.saved = JSON.stringify({trail: ["a", "b"], at: 1, since: Date.now()});
        storage.loaded();
        service.wanted = true;
        note.saved = notes;
        note.loaded();
        compare(service.word.id, "b");
        // Its own save does not count as another start.
        service.turn(-1);
        storage.saved = "{}";
        storage.loaded();
        compare(service.word.id, "a");
    }
    function test_nothing_to_show_says_why() {
        service.options = {style: "compact"};
        storage.loadFailed(2);
        service.wanted = true;
        note.loadFailed(2);
        compare(service.message, "Cannot find ~/Home/English Words.md");
        note.saved = "nothing";
        note.loaded();
        verify(service.message.startsWith("No rows") && service.word === null);
        service.turn(1);
        service.renew();
        note.saved = notes;
        note.loaded();
        compare(service.message, "");
        verify(service.word !== null);
    }
}
'''


class EnglishStateTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_service(self):
        modules = {'Quickshell': {**MODULES['Quickshell'], '!Quickshell': 'function env(n){return n==="HOME"?"/home/me":""}'},
                   'Quickshell/Io': {**MODULES['Quickshell/Io'], 'FileView': FILE_VIEW, 'StdioCollector': COLLECTOR}}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder, types in modules.items():
                target = root / 'imports' / folder
                target.mkdir(parents=True, exist_ok=True)
                lines = ['module ' + folder.replace('/', '.')]
                for name, body in types.items():
                    single = name.startswith('!')
                    name = name.lstrip('!')
                    (target / f'{name}.qml').write_text(('pragma Singleton\n' if single else '') + 'import QtQuick\nQtObject{'
                                                        + ('' if single else 'default property list<QtObject> data;') + body + '}')
                    lines.append(f"{'singleton ' if single else ''}{name} 1.0 {name}.qml")
                (target / 'qmldir').write_text('\n'.join(lines) + '\n')
            for folder in ('core', 'services'):
                (root / folder).mkdir()
            for name in ('EnglishState.qml', 'FlashcardsState.qml', 'English.js', 'TickTickAgenda.js'):
                shutil.copyfile(ROOT / 'services' / name, root / 'services' / name)
            (root / 'core/Language.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{function tr(es,en){return en}function execDetached(c){}}')
            (root / 'core/Paths.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{property string englishState:"english.json"}')
            (root / 'core/qmldir').write_text('singleton Language 1.0 Language.qml\nsingleton Paths 1.0 Paths.qml\n')
            (root / 'tst_english_state.qml').write_text(TEST)
            result = subprocess.run([str(RUNNER), '-import', str(root / 'imports'), '-input', str(root / 'tst_english_state.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout[-6000:] + result.stderr[-3000:])


if __name__ == '__main__':
    unittest.main()
