import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "English.js" as Logic

// The cards of a note to review today. The program `flashcards` (FlashCardApp)
// decides which and keeps the answers beside the notes, where the other devices
// see them; here is only its last reply.
Scope {
    id: cards

    property bool wanted: false
    property string file: ""
    property string group: "all"
    // The answer of the card in sight is shown: it must not change meanwhile.
    property bool held: false
    property var reply: null
    // The note it is about: while another one is asked for, it stays in sight.
    property string source: ""
    // Every word list of the notes, with its counts.
    property var lists: []
    property string error: ""
    readonly property bool busy: worker.running
    readonly property var word: Logic.fromCard(reply?.card ?? null)
    // New cards over today's limit, until the day changes.
    property int extra: 0
    property real asked: 0
    property bool again: false
    signal answered

    onWantedChanged: refresh()
    onGroupChanged: refresh()
    onFileChanged: {
        extra = 0;
        refresh();
    }

    function run(words) {
        asked = Date.now();
        // The program may be out of the PATH that the session gives to the bar.
        const kind = group === "all" ? [] : ["--kind", group];
        worker.command = ["sh", "-c", 'PATH="$PATH:$HOME/.local/bin:$HOME/.cargo/bin"; command -v flashcards >/dev/null || { echo \'{"missing":true}\'; exit; }; exec flashcards "$@"',
            "sh"].concat(words, ["--json", "--list", file, "--extra", String(extra)], kind);
        worker.running = true;
    }
    function refresh() {
        if (!wanted || !file)
            return;
        if (busy)
            again = true;
        else
            run(["next"]);
    }
    function mark(rating) {
        if (!busy && word)
            run(["review", word.id, String(rating)]);
    }
    // A new word was read: it is asked a while later.
    function markRead() {
        if (!busy && word)
            run(["read", word.id]);
    }
    function undo() {
        if (!busy)
            run(["undo"]);
    }
    function setNew(count) {
        if (!busy)
            run(["set", "new", String(count)]);
    }
    function more() {
        extra += 5;
        refresh();
    }
    // Something may be due, or have been studied on the phone.
    function check(now) {
        if (!wanted || held)
            return;
        if (reply?.wake && now >= reply.wake) {
            if (new Date(asked).toDateString() !== new Date(now).toDateString())
                extra = 0;
            refresh();
        } else if (now - asked >= 5 * 60000 || now < asked) {
            refresh();
        }
    }
    function read(text) {
        const about = worker.command[worker.command.indexOf("--list") + 1];
        // Another note was chosen meanwhile, and it is asked for next.
        if (about !== file)
            return;
        let result = null;
        try {
            result = JSON.parse(text);
        } catch (e) {}
        if (result?.counts) {
            reply = result;
            source = about;
            lists = result.lists ?? [];
            error = "";
            answered();
        } else if (reply && result?.error && worker.command[4] !== "next") {
            // Only that order failed, such as undoing nothing: what is in sight stays.
            again = true;
        } else {
            if (source !== file)
                reply = null;
            error = result?.missing ? Language.tr("Falta el programa flashcards: instálalo desde FlashCardApp", "The flashcards program is missing: install it from FlashCardApp")
                : result?.error || Language.tr("El programa flashcards no ha respondido", "The flashcards program did not answer");
        }
    }

    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: cards.read(text)
        }
        onExited: {
            if (!cards.again)
                return;
            cards.again = false;
            Qt.callLater(cards.refresh);
        }
    }
}
