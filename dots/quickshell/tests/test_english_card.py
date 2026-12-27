"""The card of the vocabulary widget, drawn: long examples and reading them whole."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from tests.test_desktop_monitors import MODULES, ROOT, RUNNER, SINGLETONS

TEST = r'''import QtQuick
import QtTest
import "modules/desktop/english"
import "services/English.js" as Logic
TestCase {
    id: test
    name: "EnglishCard"
    when: windowShown
    visible: true
    width: 640
    height: 440
    // Where to leave the pictures, to look at them.
    readonly property string folder: "@FOLDER@"
    readonly property string mind: "Sharp mind, picks up on all the details and subtle cues, breaks down great arc-wide points with a single watch, and to ==top it all off==, she allows herself to really feel for characters in animation even if it's her first anime. This is going to be incredible."
    Component {
        id: state
        QtObject {
            property var word: null
            property string face: "read"
            property var review: ({mode: "read", choices: [], counts: {learning: 0, due: 0, new: 1, seen: 0, total: 1, learnt: 0}, wake: null})
            property bool alone: false
            property bool gapable: true
            property bool revealed: false
            property var known: []
            property var lists: []
            property string reviewError: ""
            property real asked: 0
        }
    }
    Component { id: maker; EnglishView {} }
    Component { id: ground; Rectangle { color: "#1b2030" } }

    function entry(word, example, meaning) {
        const e = {id: word, kind: "phrasal", word: word, ipa: "/x/", meaning: meaning ?? "rematar", example: example};
        e.parts = Logic.parts(e);
        return e;
    }
    function show(word, face, look) {
        const english = createTemporaryObject(state, test, {word: word, face: face ?? "read"});
        const back = createTemporaryObject(ground, test, {width: 300, height: 212});
        const view = createTemporaryObject(maker, back, {english: english, look: look ?? "card", x: 8, y: 8});
        waitForRendering(view);
        return view;
    }
    function named(view, name) { return findChild(view, name); }
    function plain(item) { return item.text.replace(/<[^>]+>/g, ""); }
    function example(view) {
        const find = item => item.shown !== undefined && item.visible ? item : Array.from(item.children).map(find).find(found => found);
        return find(view);
    }
    function save(view, name) {
        if (!folder) return;
        let done = false;
        view.parent.grabToImage(result => { result.saveToFile(folder + "/" + name + ".png"); done = true; }, Qt.size(900, 636));
        tryVerify(() => done);
    }
    function test_a_short_example_is_whole() {
        const view = show(entry("to wind up", "They get very ==wound up=="));
        compare(plain(example(view)), "They get very wound up");
        verify(!named(view, "english-more-text").visible);
        view.tap(60, 125);
        verify(!named(view, "english-reading").visible);
        save(view, "corta");
    }
    function test_a_long_one_is_cut_and_read_whole() {
        const view = show(entry("to top off", mind)), cut = example(view);
        verify(!cut.truncated && cut.lineCount <= 2);
        verify(plain(cut).startsWith("…and to top it all off, she"), plain(cut));
        verify(named(view, "english-more-text").visible && named(view, "english-read").visible);
        save(view, "fragmento");
        // Somewhere else does nothing.
        view.tap(60, 45);
        verify(!named(view, "english-reading").visible);
        view.tap(60, cut.y + 5);
        const whole = named(view, "english-reading");
        verify(whole.visible && !whole.truncated && !named(view, "english-read").visible && !named(view, "english-word").visible);
        compare(plain(whole), mind.replace(/==/g, ""));
        compare(named(view, "english-reading-title").text, "to top off");
        verify(whole.contentHeight <= whole.height + 1);
        save(view, "entera");
        view.tap(60, 100);
        verify(!whole.visible && named(view, "english-read").visible);
        // Another word starts as a card.
        view.tap(60, cut.y + 5);
        verify(whole.visible);
        view.english.word = entry("to clutch up", "He's gonna clutch up");
        verify(!whole.visible);
    }
    function test_the_gap_is_in_sight_and_not_given_away() {
        const view = show(entry("to top off", mind), "gap"), cut = named(view, "english-sentence");
        verify(plain(cut).includes("______") && !cut.truncated && cut.lineCount <= 2, plain(cut));
        save(view, "hueco");
        view.tap(60, cut.y + 5);
        const whole = named(view, "english-reading");
        verify(whole.visible && whole.text.includes("______") && !whole.text.includes("top it all"));
        compare(named(view, "english-reading-title").text, "rematar");
        save(view, "hueco-entero");
        view.tap(60, 100);
        const before = plain(cut);
        view.english.revealed = true;
        compare(plain(cut), before.replace("______", "top it all off"));
        verify(!cut.truncated);
    }
    function test_the_other_styles_show_the_word_too() {
        const compact = example(show(entry("to top off", mind), "browse", "compact"));
        verify(plain(compact).includes("top it all off") && compact.lineCount === 1 && !compact.truncated, plain(compact));
    }
}
'''


class EnglishCardTests(unittest.TestCase):
    @unittest.skipUnless(RUNNER.exists(), 'Qt Quick Test unavailable')
    def test_card(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for folder, types in MODULES.items():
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
            for folder in ('core', 'services', 'widgets'):
                (root / folder).mkdir()
            shutil.copytree(ROOT / 'modules/desktop', root / 'modules/desktop')
            shutil.copyfile(ROOT / 'services/English.js', root / 'services/English.js')
            for name, body in SINGLETONS.items():
                if name == 'Appearance':
                    body = body.replace('uiFont:""', 'uiFont:"Google Sans Flex"')
                (root / 'core' / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject{' + body + '}')
            (root / 'core/qmldir').write_text(''.join(f'singleton {n} 1.0 {n}.qml\n' for n in SINGLETONS))
            (root / 'widgets/qmldir').write_text('SurfaceEdge 1.0 SurfaceEdge.qml\n')
            (root / 'widgets/SurfaceEdge.qml').write_text('import QtQuick\nItem{property real radius;property real strength}')
            (root / 'tst_card.qml').write_text(TEST.replace('@FOLDER@', os.environ.get('PICTURES', '')))
            result = subprocess.run([str(RUNNER), '-import', str(root / 'imports'), '-input', str(root / 'tst_card.qml')],
                                    env={**os.environ, 'QT_QPA_PLATFORM': 'offscreen'},
                                    capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stdout[-6000:] + result.stderr[-3000:])


if __name__ == '__main__':
    unittest.main()
