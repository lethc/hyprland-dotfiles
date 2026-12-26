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
        start();
        compare(service.words.length, 4);
        const first = service.word.id;
        compare(JSON.parse(storage.saved).trail, [first]);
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
        start();
        service.options = {style: "gap", group: "word"};
        compare(service.words.map(e => e.id), ["a", "b"]);
        verify(["a", "b"].includes(service.word.id));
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
        worker.stdout.give(JSON.stringify(Object.assign({card: card, choices: [], counts: {new: 1}, wake: null}, more)));
        worker.running = false;
        worker.exited(0, 0);
        wait(1);
    }
    function test_review() {
        start();
        verify(!worker.running);
        service.options = {style: "review", group: "word"};
        compare(asked(), "next --extra 0 --kind word");
        compare(service.word, null);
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
    }
    function test_review_looks_again_when_there_may_be_something() {
        start();
        service.options = {style: "review"};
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
    function test_review_says_what_is_wrong() {
        start();
        service.options = {style: "review"};
        worker.stdout.give('{"missing":true}');
        verify(service.reviewError.startsWith("The flashcards program is missing") && service.message === service.reviewError);
        worker.stdout.give('{"error":"no"}');
        compare(service.reviewError, "no");
        worker.stdout.give("");
        verify(service.reviewError.length > 0);
        reply("x");
        compare([service.reviewError, service.message], ["", ""]);
        service.options = {};
        compare(service.message, "");
    }
    function test_it_goes_on_after_a_restart() {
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
