import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "English.js" as Logic
import "TickTickAgenda.js" as Agenda

// The words of the vocabulary widget, one state for every monitor. They come
// from a note of the user, one for each language, which is only read; what was
// seen and reviewed is kept apart.
Scope {
    id: english

    // {style, group, period, file}
    property var options: ({})
    property bool wanted: false
    readonly property string look: Logic.styleOf(options.style)
    // Only some languages have phrasal verbs.
    readonly property bool mixed: entries.some(entry => entry.kind === "phrasal")
    readonly property string group: !read || mixed ? Logic.groupOf(options.group) : "all"
    readonly property int period: Logic.periodOf(options.period)
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string file: (typeof options.file === "string" && options.file || "~/Home/English Words.md").replace(/^~(?=\/)/, home)
    readonly property string shownFile: shorten(file)
    // The notes to choose from, {name, file, chosen, left}, when there are several.
    readonly property var lists: flashcards.lists.length < 2 ? [] : flashcards.lists.map(list => {
        const chosen = list.path === file;
        return {name: list.name, file: shorten(list.path), chosen: chosen, left: Logic.left(chosen && review && look === "card" ? review.counts : list.counts)};
    })
    readonly property string list: lists.find(list => list.chosen)?.name ?? ""

    property var entries: []
    // The note they are from.
    property string source: ""
    // The note was read, or tried to.
    property bool read: false
    property bool missing: false
    readonly property var words: Logic.pool(entries, group)
    readonly property string message: !read ? "" : missing ? Language.tr("No se encuentra ", "Cannot find ") + shownFile
        : words.length ? "" : Language.tr("No hay filas «palabra = significado, e.g. ejemplo» que mostrar en ", "No rows “word = meaning, e.g. example” to show in ") + shownFile

    // By note, to go on where each one was left.
    property var memories: ({})
    readonly property var blank: Logic.restore(null)
    readonly property var memory: memories[source] ?? blank
    property bool ready: false
    property string today: Agenda.key(new Date())
    // The card goes with the reviews. Without the program it only shows words,
    // as the compact one.
    readonly property bool alone: look === "card" && !!flashcards.error
    readonly property bool random: look === "compact" || alone
    // The words to look through: the one being asked comes first, whole.
    readonly property var known: alone ? words : (flashcards.word && review?.mode !== "read" ? [flashcards.word] : []).concat((review?.browse ?? []).map(Logic.fromCard))
    readonly property bool gapable: !!flashcards.word?.parts[1]
    // What the user wants to see instead of what is due, for a while.
    property string chosen: ""
    property real chosenAt: 0
    readonly property string face: look !== "card" ? "" : Logic.face(alone ? "" : review?.mode ?? (flashcards.word ? "recall" : ""), chosen, gapable, known.length > 0)
    property string browsed: ""
    property real browsedAt: 0
    readonly property var word: random && face !== "done" ? Logic.find(words, memory.trail[memory.at])
        : face === "browse" ? Logic.find(known, browsed) ?? known[0] ?? null : face === "done" ? null : flashcards.word
    readonly property var daily: look === "list" ? memory.day.ids.map(id => Logic.find(words, id)).filter(entry => entry) : []
    // The last reply of the review: the counts and the possible answers.
    readonly property var review: flashcards.reply
    readonly property real asked: flashcards.asked
    readonly property string reviewError: flashcards.error
    // The meaning of the review, or the missing word, is in sight.
    property bool revealed: false
    // The open one of the day's list.
    property int open: 0
    readonly property string current: word?.id ?? ""

    onCurrentChanged: revealed = false
    onFaceChanged: revealed = false
    onRandomChanged: settle()
    onLookChanged: {
        revealed = false;
        chosen = "";
        open = 0;
        settle();
    }
    onFileChanged: {
        chosen = browsed = "";
        revealed = false;
        open = 0;
    }
    onWordsChanged: settle()
    onPeriodChanged: settle()
    onWantedChanged: settle()

    function store(state) {
        if (state === memory)
            return;
        memories = Object.assign({}, memories, {[source]: state});
        storage.setText(JSON.stringify({notes: memories}, null, 2));
    }
    function shorten(path) { return path.startsWith(home + "/") ? "~" + path.slice(home.length) : path; }
    function settle() {
        if (!ready || !wanted || look !== "list" && !random)
            return;
        today = Agenda.key(new Date());
        store(Logic.settle(memory, words, look, period, Date.now(), today, Math.random));
    }
    // "card", "recall" or "gap"; "" goes back to what is due.
    function choose(what) {
        // A new word is already shown as a card: the next ones follow their way.
        chosen = what === "card" && review?.mode === "read" ? "" : what;
        chosenAt = Date.now();
        if (flashcards.word)
            browsed = "";
    }
    function browse(steps) {
        const at = Math.max(0, known.findIndex(entry => entry.id === browsed)), size = known.length;
        browsed = known[((at + steps) % size + size) % size].id;
        browsedAt = chosenAt = Date.now();
    }
    // Another word: of the known ones, of the trail or of the day's list. What
    // is being asked only leaves with an answer.
    function turn(steps) {
        if (face === "browse" && !alone)
            return browse(steps);
        if (!ready || !words.length)
            return;
        if (look === "list")
            open = ((open + steps) % daily.length + daily.length) % daily.length;
        else if (random)
            store(Logic.turn(memory, words, steps, Date.now(), Math.random));
    }
    function renew() {
        if (look === "list" && ready && words.length) {
            open = 0;
            store(Logic.daily(memory, words, today, true, Math.random));
        } else {
            turn(1);
        }
    }
    function markRead() { flashcards.markRead(); }
    function mark(rating) { flashcards.mark(rating); }
    function undo() { flashcards.undo(); }
    function more() { flashcards.more(); }
    function setNew(count) { flashcards.setNew(count); }
    // What time brings: a word that has been in sight long enough, and the end
    // of what the user chose, so that the reviews are not forgotten behind it.
    function tick(now) {
        if (chosen && (now - chosenAt >= 10 * 60000 || now < chosenAt))
            chosen = "";
        if (face === "browse" && !alone && period && (now - browsedAt >= period * 60000 || now < browsedAt)) {
            const since = chosenAt;
            if (browsedAt)
                browse(1);
            browsedAt = now;
            chosenAt = since;
        }
        settle();
        flashcards.check(now);
    }
    function openFile() {
        // A note inside an Obsidian vault opens there, whatever handles .md.
        Language.execDetached(["sh", "-c", 'd=$(dirname "$1"); while [ "$d" != / ] && [ "$d" != . ]; do [ -d "$d/.obsidian" ] && exec xdg-open "obsidian://open?path=$2"; d=$(dirname "$d"); done; exec xdg-open "$1"',
            "sh", file, encodeURIComponent(file)]);
    }

    FlashcardsState {
        id: flashcards
        property string last: ""
        wanted: english.wanted
        file: english.file
        group: english.group
        held: english.revealed
        // The same card may come again when it is the only one.
        onAnswered: {
            english.revealed = false;
            if (english.chosen !== "card" && last !== (word?.id ?? ""))
                english.chosen = "";
            last = word?.id ?? "";
        }
    }
    FileView {
        id: note
        path: english.wanted ? english.file : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            english.missing = false;
            english.source = english.file;
            english.entries = Logic.parse(text());
            // The first time they are asked for anyway.
            if (english.read)
                flashcards.refresh();
            english.read = true;
        }
        onLoadFailed: {
            if (!path)
                return;
            english.missing = true;
            english.source = english.file;
            english.entries = [];
            english.read = true;
        }
    }
    FileView {
        id: storage
        path: Paths.englishState
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (english.ready)
                return;
            try {
                english.memories = Logic.restoreNotes(JSON.parse(text()), english.file);
            } catch (e) {}
            english.ready = true;
            english.settle();
        }
        onLoadFailed: {
            english.ready = true;  // First run: no file yet.
            english.settle();
        }
    }
    Timer {
        interval: 30000
        repeat: true
        running: english.wanted
        onTriggered: {
            // A note that was not there may be back.
            if (english.missing)
                note.reload();
            english.tick(Date.now());
        }
    }
    IpcHandler {
        target: "english"
        function next(): void { english.turn(1); }
        function previous(): void { english.turn(-1); }
        function undo(): void { english.undo(); }
        function status(): string {
            return JSON.stringify({list: english.list, lists: english.lists, style: english.look, face: english.face, group: english.group, period: english.period, words: english.words.length,
                word: english.word?.word ?? "", daily: english.daily.map(entry => entry.word), review: english.review?.counts ?? null, message: english.message});
        }
    }
}
