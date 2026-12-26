import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "English.js" as Logic
import "TickTickAgenda.js" as Agenda

// The words of the vocabulary widget, one state for every monitor. They come
// from a note of the user, which is only read; what was seen and reviewed is
// kept apart.
Scope {
    id: english

    // {style, group, period, file}
    property var options: ({})
    property bool wanted: false
    readonly property string look: Logic.styleOf(options.style)
    readonly property string group: Logic.groupOf(options.group)
    readonly property int period: Logic.periodOf(options.period)
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string file: (typeof options.file === "string" && options.file || "~/Home/English Words.md").replace(/^~(?=\/)/, home)
    readonly property string shownFile: file.startsWith(home + "/") ? "~" + file.slice(home.length) : file

    property var entries: []
    // The note was read, or tried to.
    property bool read: false
    property bool missing: false
    readonly property var words: Logic.pool(entries, group, look)
    readonly property string message: !read ? "" : missing ? Language.tr("No se encuentra ", "Cannot find ") + shownFile
        : words.length ? "" : Language.tr("No hay filas «palabra = significado, e.g. ejemplo» que mostrar en ", "No rows “word = meaning, e.g. example” to show in ") + shownFile

    property var memory: Logic.restore(null)
    property bool ready: false
    property string today: Agenda.key(new Date())
    readonly property var word: Logic.find(words, look === "review" ? memory.card : memory.trail[memory.at])
    readonly property var daily: look === "list" ? memory.day.ids.map(id => Logic.find(words, id)).filter(entry => entry) : []
    readonly property int reviewed: Logic.reviewed(memory, today)
    // The meaning of the review, or the missing word, is in sight.
    property bool revealed: false
    // The open one of the day's list.
    property int open: 0
    readonly property string current: word?.id ?? ""

    onCurrentChanged: revealed = false
    onLookChanged: {
        revealed = false;
        open = 0;
        settle();
    }
    onWordsChanged: settle()
    onPeriodChanged: settle()
    onWantedChanged: settle()

    function store(state) {
        if (state === memory)
            return;
        memory = state;
        storage.setText(JSON.stringify(state, null, 2));
    }
    function settle() {
        if (!ready || !wanted)
            return;
        today = Agenda.key(new Date());
        store(Logic.settle(memory, words, look, period, Date.now(), today, Math.random));
    }
    // Another word: of the trail, of the day's list, or the whole list.
    function turn(steps) {
        if (!ready || !words.length)
            return;
        if (look === "list")
            open = ((open + steps) % daily.length + daily.length) % daily.length;
        else if (look !== "review")
            store(Logic.turn(memory, words, steps, Date.now(), Math.random));
    }
    function renew() {
        if (!ready || !words.length)
            return;
        if (look === "list") {
            open = 0;
            store(Logic.daily(memory, words, today, true, Math.random));
        } else if (look === "review") {
            store(Object.assign({}, memory, {card: Logic.draw(memory, words, Date.now(), Math.random)}));
        } else {
            turn(1);
        }
    }
    function mark(known) {
        today = Agenda.key(new Date());
        store(Logic.mark(memory, words, known, Date.now(), today, Math.random));
        // The same card again when it is the only one.
        revealed = false;
    }
    function openFile() {
        // A note inside an Obsidian vault opens there, whatever handles .md.
        Language.execDetached(["sh", "-c", 'd=$(dirname "$1"); while [ "$d" != / ] && [ "$d" != . ]; do [ -d "$d/.obsidian" ] && exec xdg-open "obsidian://open?path=$2"; d=$(dirname "$d"); done; exec xdg-open "$1"',
            "sh", file, encodeURIComponent(file)]);
    }

    FileView {
        id: note
        path: english.wanted ? english.file : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            english.missing = false;
            english.entries = Logic.parse(text());
            english.read = true;
        }
        onLoadFailed: {
            if (!path)
                return;
            english.missing = true;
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
                english.memory = Logic.restore(JSON.parse(text()));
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
            english.settle();
        }
    }
    IpcHandler {
        target: "english"
        function next(): void { english.turn(1); }
        function previous(): void { english.turn(-1); }
        function status(): string {
            return JSON.stringify({style: english.look, group: english.group, period: english.period, words: english.words.length,
                word: english.word?.word ?? "", daily: english.daily.map(entry => entry.word), reviewed: english.reviewed, message: english.message});
        }
    }
}
