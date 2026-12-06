pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../services/EmojiLogic.js" as Logic
import "../widgets"

// The emoji picker of the universal search: category tabs, a grid of emojis,
// and under it the selected emoji with its words and the skin-tone choice.
// Typing and the launcher's frame stay in AppLauncher; this owns the grid
// selection and answers the keys the launcher forwards.
Item {
    id: pane
    required property var launcher
    required property var store
    property string query: ""
    // -1 is the recent emojis; 0… are the store's groups. Unset opens Recientes
    // when there are any and the first group otherwise.
    property int chosenGroup: -2
    property int selected: 0
    property bool copied: false
    readonly property bool searching: query.trim() !== ""
    readonly property var recentList: Logic.recentEntries(store.emojis, store.recents)
    readonly property int activeGroup: chosenGroup !== -2 && (chosenGroup >= 0 || recentList.length) ? chosenGroup : (recentList.length ? -1 : 0)
    readonly property var entries: !store.loaded ? [] : searching ? Logic.search(store.emojis, query)
        : activeGroup === -1 ? recentList : Logic.inGroup(store.emojis, activeGroup)
    readonly property var current: entries[selected] ?? null
    readonly property int columns: Math.max(1, Math.floor(grid.width / 46))
    readonly property var skinSamples: ["👋", "👋🏻", "👋🏼", "👋🏽", "👋🏾", "👋🏿"]
    readonly property string emojiFont: "Noto Color Emoji"
    readonly property var tabs: {
        const icons = ["😀", "🐻", "🍔", "✈️", "🎉", "⚽", "💡", "🔣", "🏁"];
        const result = recentList.length ? [{group: -1, icon: "🕘", label: Language.tr("Recientes", "Recent")}] : [];
        store.groups.forEach((g, i) => result.push({group: i, icon: icons[i] ?? "•", label: Language.english ? g.en : g.es}));
        return result;
    }

    signal chosen(var entry, bool keepOpen)

    onEntriesChanged: selected = 0
    function reveal() { grid.positionViewAtIndex(selected, GridView.Contain); }
    function move(delta) {
        if (!entries.length) return;
        selected = Math.max(0, Math.min(entries.length - 1, selected + delta));
        reveal();
    }
    function cycleGroup(step) {
        const order = tabs.map(t => t.group);
        const at = Math.max(0, order.indexOf(activeGroup));
        chosenGroup = order[(at + step + order.length) % order.length];
    }
    function flash() {
        copied = true;
        copiedTimer.restart();
    }
    // True when the key was an emoji-picker key.
    function handleKey(event) {
        const ctrl = !!(event.modifiers & Qt.ControlModifier);
        const alt = !!(event.modifiers & Qt.AltModifier);
        const rows = Math.max(1, Math.floor(grid.height / grid.cellHeight) - 1);
        switch (event.key) {
        case Qt.Key_Left: move(-1); return true;
        case Qt.Key_Right: move(1); return true;
        case Qt.Key_Up: move(-columns); return true;
        case Qt.Key_Down: move(columns); return true;
        case Qt.Key_PageUp: move(-columns * rows); return true;
        case Qt.Key_PageDown: move(columns * rows); return true;
        case Qt.Key_Tab:
        case Qt.Key_Backtab:
            if (searching) move(event.key === Qt.Key_Backtab ? -1 : 1);
            else cycleGroup(event.key === Qt.Key_Backtab ? -1 : 1);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (current) chosen(current, ctrl);
            return true;
        }
        if (alt && event.key >= Qt.Key_0 && event.key <= Qt.Key_5) {
            store.setSkin(event.key - Qt.Key_0);
            return true;
        }
        return false;
    }

    Timer { id: copiedTimer; interval: 1100; onTriggered: pane.copied = false }

    Row {
        id: tabRow
        x: 4; y: 0; spacing: 6; height: 30
        visible: !pane.searching
        Repeater {
            model: pane.tabs
            Rectangle {
                id: tab
                required property var modelData
                width: 40; height: 28
                radius: pane.launcher.i3 ? 0 : DesktopStyle.kali ? 4 : 9
                color: pane.activeGroup === modelData.group ? pane.launcher.selFill : tabMouse.containsMouse ? pane.launcher.hoverFill : pane.launcher.controlFill
                Text {
                    anchors.centerIn: parent
                    text: tab.modelData.icon
                    font.family: pane.emojiFont; font.pixelSize: 15
                }
                MouseArea {
                    id: tabMouse
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: pane.chosenGroup = tab.modelData.group
                }
                ToolTip { visible: tabMouse.containsMouse; text: tab.modelData.label; delay: 400 }
            }
        }
    }
    Text {
        x: 6; y: 0; height: 30
        visible: pane.searching
        verticalAlignment: Text.AlignVCenter
        text: pane.entries.length + (pane.entries.length === 1 ? Language.tr(" resultado", " result") : Language.tr(" resultados", " results"))
        color: pane.launcher.inkMuted
        font.family: pane.launcher.uiFont; font.pixelSize: 12
    }
    GridView {
        id: grid
        x: 0; y: 38; width: parent.width
        height: parent.height - y - preview.height - 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: width / Math.max(1, Math.floor(width / 46))
        cellHeight: 46
        model: pane.entries
        delegate: Rectangle {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            color: "transparent"
            Rectangle {
                anchors.fill: parent; anchors.margins: 2
                radius: pane.launcher.i3 ? 0 : DesktopStyle.kali ? 4 : 10
                color: pane.selected === cell.index ? pane.launcher.selFill : "transparent"
            }
            Text {
                anchors.centerIn: parent
                text: Logic.withSkin(cell.modelData, pane.store.skin)
                font.family: pane.emojiFont; font.pixelSize: 26
            }
            MouseArea {
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                // Moving the pointer selects; a wheel scroll under a still pointer must not.
                onPositionChanged: pane.selected = cell.index
                onClicked: mouse => pane.chosen(cell.modelData, !!(mouse.modifiers & Qt.ControlModifier))
            }
        }
    }
    Text {
        anchors.centerIn: grid
        visible: !pane.entries.length
        width: grid.width - 40
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
        text: pane.store.error ? pane.store.error
            : !pane.store.loaded ? Language.tr("Cargando…", "Loading…")
            : Language.tr("Sin resultados · prueba «corazón», «gato» o «risa»", "No results · try “heart”, “cat” or “laugh”")
        color: pane.launcher.inkMuted
        font.family: pane.launcher.uiFont; font.pixelSize: 13
    }
    Rectangle {
        id: preview
        anchors.bottom: parent.bottom
        width: parent.width; height: 60
        radius: pane.launcher.i3 ? 0 : DesktopStyle.kali ? 4 : 12
        color: pane.launcher.controlFill
        Text {
            id: big
            x: 14; width: 40; anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: pane.current ? Logic.withSkin(pane.current, pane.store.skin) : ""
            font.family: pane.emojiFont; font.pixelSize: 34
        }
        Column {
            x: 66; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 66 - skinRow.width - 24; spacing: 3
            Text {
                width: parent.width
                text: pane.copied ? Language.tr("Copiado", "Copied") : pane.current ? Logic.title(pane.current, Language.english) : ""
                textFormat: Text.PlainText; elide: Text.ElideRight
                color: pane.copied ? pane.launcher.inkAccent : pane.launcher.ink
                font.family: pane.launcher.uiFont; font.pixelSize: 14; font.bold: true
            }
            Text {
                width: parent.width
                text: pane.current ? Logic.subtitle(pane.current, Language.english) : ""
                textFormat: Text.PlainText; elide: Text.ElideRight
                color: pane.launcher.inkMuted
                font.family: pane.launcher.uiFont; font.pixelSize: 11
            }
        }
        Row {
            id: skinRow
            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Repeater {
                model: pane.skinSamples
                Rectangle {
                    id: tone
                    required property string modelData
                    required property int index
                    width: 28; height: 28
                    radius: pane.launcher.i3 ? 0 : DesktopStyle.kali ? 4 : 8
                    color: pane.store.skin === index ? pane.launcher.selFill : toneMouse.containsMouse ? pane.launcher.hoverFill : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: tone.modelData
                        font.family: pane.emojiFont; font.pixelSize: 15
                    }
                    MouseArea {
                        id: toneMouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: pane.store.setSkin(tone.index)
                    }
                    ToolTip { visible: toneMouse.containsMouse; text: tone.index === 0 ? Language.tr("Tono predeterminado (Alt+0)", "Default tone (Alt+0)") : Language.tr("Tono de piel ", "Skin tone ") + tone.index + " (Alt+" + tone.index + ")"; delay: 400 }
                }
            }
        }
    }
}
