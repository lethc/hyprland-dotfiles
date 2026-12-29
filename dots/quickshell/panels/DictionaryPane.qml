pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// The dictionary of the universal search: every meaning of the word being typed,
// in Spanish or English, and those of the word it comes from when it is a form.
// The word is typed in AppLauncher; this only shows it.
Item {
    id: pane
    required property var universal
    property string source: ""
    // The language picked with the buttons; empty is the one of the interface.
    property string chosen: ""
    property int current: 0
    property bool copied: false
    readonly property var languages: ["es", "en"]
    readonly property bool online: universal.enabledSources.includes("online")
    readonly property bool blank: source.trim() === ""
    readonly property string language: pick(universal.definitions, chosen, Language.english ? "en" : "es")
    readonly property var entry: universal.definitions[language] || ({state: ""})
    readonly property bool found: entry.state === "found" && !blank && online
    // What the pane would take to show everything.
    readonly property real wanted: found ? 48 + list.implicitHeight + 46 : 0
    // Where else to look: the language shown, or both when the word is in neither.
    readonly property var sites: blank || !online || universal.defining ? [] : found ? entry.sites || []
        : languages.reduce((all, code) => all.concat(universal.definitions[code]?.sites || []), [])
    signal copyRequested(string text)
    signal siteRequested(string url)
    signal finished()

    function stateOf(definitions, code) { return definitions[code]?.state || ""; }
    // The preferred language while it may have the word, or the other one. With none
    // picked, a mere form gives way to a word of the other: «time» is English before
    // it is a form of «timar», though the meanings of «timar» come with it.
    function pick(definitions, picked, usual) {
        const first = picked || usual;
        const second = first === "es" ? "en" : "es";
        const other = stateOf(definitions, second);
        if (stateOf(definitions, first) === "found")
            return !picked && definitions[first].form && other === "found" && !definitions[second].form ? second : first;
        return stateOf(definitions, first) === "" || other !== "found" ? first : second;
    }
    function reset() { chosen = ""; current = 0; copied = false; }
    function show(code) {
        if (stateOf(universal.definitions, code) === "found") chosen = code;
    }
    function copy(text) {
        copyRequested(text);
        copied = true;
        copiedTimer.restart();
    }
    function move(delta) {
        if (!found) return;
        current = Math.max(0, Math.min(entry.senses.length - 1, current + delta));
        const row = list.row(current);
        if (!row) return;
        if (row.y < scroller.contentY) scroller.contentY = row.y;
        else if (row.y + row.height + 6 > scroller.contentY + scroller.height) scroller.contentY = row.y + row.height + 6 - scroller.height;
    }
    // Returns whether the key was for the dictionary.
    function handleKey(event) {
        const ctrl = !!(event.modifiers & Qt.ControlModifier);
        if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !ctrl)) move(1);
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) move(-1);
        else if (event.key === Qt.Key_PageDown) move(5);
        else if (event.key === Qt.Key_PageUp) move(-5);
        else if (ctrl && event.key === Qt.Key_S) show(language === "es" ? "en" : "es");
        else if (ctrl && event.key === Qt.Key_O && sites.length) siteRequested(sites[0].url);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            // While a new word is being looked up the old one is still in sight.
            if (found && !universal.defining) { copyRequested(entry.senses[current].text); finished(); }
        } else if (ctrl && event.key === Qt.Key_C && found) copy(entry.senses[current].text);
        else return false;
        return true;
    }
    onEntryChanged: { current = 0; copied = false; scroller.contentY = 0; }

    Timer {
        id: copiedTimer
        interval: 1600
        onTriggered: pane.copied = false
    }
    Rectangle {
        anchors.fill: parent
        visible: pane.found
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
        color: Appearance.selection
        opacity: pane.universal.defining ? .6 : 1
        Behavior on opacity { NumberAnimation { duration: 120 } }

        Text {
            objectName: "dictionary-word"
            x: 16
            y: 10
            width: links.x - x - 10
            text: pane.found ? pane.entry.title : ""
            textFormat: Text.PlainText
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 23
            font.bold: true
            elide: Text.ElideRight
        }
        DictionarySites {
            id: links
            x: parent.width - width - 12
            y: 12
            sites: pane.found ? pane.sites : []
            onOpened: url => pane.siteRequested(url)
        }
        Flickable {
            id: scroller
            objectName: "dictionary-scroller"
            // Room at the left for the edge of the current meaning.
            x: 8
            y: 48
            width: parent.width - 20
            height: parent.height - y - 36
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: list.implicitHeight + 6
            ScrollBar.vertical: ScrollBar { policy: scroller.contentHeight > scroller.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
            AnswerSenses {
                id: list
                x: 8
                y: 3
                width: scroller.width - 24
                grouped: true
                senses: pane.found ? pane.entry.senses : []
                more: pane.found ? pane.entry.more : 0
                current: pane.current
                ink: Theme.text
                inkMuted: Theme.muted
                inkAccent: Theme.accent
                onPicked: index => pane.current = index
                onChosen: text => pane.copy(text)
            }
        }
        Text {
            objectName: "dictionary-status"
            x: 16
            y: parent.height - 26
            width: Math.min(implicitWidth, parent.width - 32)
            elide: Text.ElideRight
            text: pane.copied ? Language.tr("✓ Acepción copiada", "✓ Meaning copied") : pane.found ? Language.tr("Fuente: ", "Source: ") + pane.entry.provider : ""
            color: pane.copied || link.containsMouse ? Theme.accent : Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 10
            MouseArea {
                id: link
                anchors.fill: parent
                enabled: pane.found && !!pane.entry.url
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Language.execDetached(["xdg-open", pane.entry.url])
                ToolTip.visible: containsMouse
                ToolTip.text: Language.tr("Abrir fuente", "Open source")
            }
        }
    }
    Column {
        visible: !pane.found
        anchors.centerIn: parent
        width: parent.width - 40
        spacing: 10
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "dictionary"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 40
            color: Theme.muted
        }
        Text {
            objectName: "dictionary-message"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: {
                const states = pane.languages.map(code => pane.stateOf(pane.universal.definitions, code));
                if (!pane.online) return Language.tr("Las respuestas en línea están desactivadas, y el diccionario las necesita.", "Online answers are off, and the dictionary needs them.");
                if (pane.blank) return Language.tr("Escribe una palabra, en español o en inglés\nNo hace falta poner las tildes", "Type a word, in English or Spanish\nAccents are not needed");
                if (pane.universal.defining) return Language.tr("Buscando…", "Searching…");
                if (states.includes("invalid")) return Language.tr("Escribe una palabra o una expresión corta, sin números ni signos.", "Type a word or a short phrase, without numbers or symbols.");
                if (states.includes("error")) return Language.tr("No se pudo consultar el diccionario. Revisa la conexión e inténtalo de nuevo.", "Could not reach the dictionary. Check the connection and try again.");
                return Language.tr("No se encontró «" + pane.source.trim() + "»", "“" + pane.source.trim() + "” was not found");
            }
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        DictionarySites {
            objectName: "dictionary-elsewhere"
            anchors.horizontalCenter: parent.horizontalCenter
            sites: pane.found ? [] : pane.sites
            visible: sites.length > 0
            onOpened: url => pane.siteRequested(url)
        }
        DesktopButton {
            objectName: "dictionary-enable"
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !pane.online
            text: Language.tr("Activarlas", "Turn them on")
            onClicked: pane.universal.toggleSource("online")
        }
    }
}
