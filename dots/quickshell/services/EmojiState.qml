pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../core"
import "EmojiLogic.js" as Logic

// One instance for every monitor: the emoji list (read on first use), the
// recently chosen emojis and the preferred skin tone.
Scope {
    id: store
    property var groups: []
    property var emojis: []
    property var recents: []
    // 0 is the default yellow; 1–5 go from light to dark.
    property int skin: 0
    property bool loaded: false
    property bool ready: false
    // wtype can type into the focused window; without it an emoji is only copied.
    property bool canType: false
    property string error: ""

    function load() {
        if (!loaded && data.path === "")
            data.path = Paths.emojiData;
    }
    function use(base) {
        recents = Logic.pushRecent(recents, base);
        save();
    }
    function setSkin(value) {
        skin = Math.max(0, Math.min(5, value));
        save();
    }
    function save() {
        if (ready)
            settings.setText(JSON.stringify({recents: recents, skin: skin}, null, 2));
    }

    FileView {
        id: data
        blockLoading: true
        onLoaded: {
            try {
                const prepared = Logic.prepare(JSON.parse(text()));
                store.groups = prepared.groups;
                store.emojis = prepared.emojis;
                store.loaded = true;
            } catch (e) {
                store.error = Language.tr("No se pudo leer la lista de emojis.", "Could not read the emoji list.");
            }
        }
        onLoadFailed: store.error = Language.tr("No se encontró la lista de emojis.", "The emoji list was not found.")
    }
    FileView {
        id: settings
        blockLoading: true
        path: Paths.emojiState
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (Array.isArray(saved.recents))
                    store.recents = saved.recents.filter(item => typeof item === "string").slice(0, 32);
                if (Number.isInteger(saved.skin))
                    store.skin = Math.max(0, Math.min(5, saved.skin));
            } catch (e) {
                // A damaged file is replaced by the next choice.
            }
            store.ready = true;
        }
        // No file yet is the normal first run.
        onLoadFailed: store.ready = true
        onSaveFailed: store.error = Language.tr("No se pudieron guardar los emojis recientes.", "Could not save recent emojis.")
    }
    Process {
        command: ["sh", "-c", "command -v wtype"]
        running: true
        onExited: code => store.canType = code === 0
    }
}
