pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PanelWindow {
    id: menu
    required property var barWindow
    required property var state
    readonly property bool opened: !!state.request && state.request.monitor === barWindow.screen.name
    property var payload: ({id: "", mode: "select", prompt: "", initial: "", items: []})
    property int selected: 0
    readonly property bool webMode: payload.mode === "web"
    readonly property bool inputMode: payload.mode === "input"
    readonly property var matches: {
        const words = search.text.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean);
        return inputMode ? [] : payload.items.filter(item => words.every(word => item.label.toLocaleLowerCase().includes(word)));
    }
    function cancel() { state.finish(payload.id, null); }
    function accept() {
        if (!opened) return;
        if (inputMode) {
            if (search.text.trim()) state.finish(payload.id, search.text.trim());
        } else if (matches[selected]) state.finish(payload.id, matches[selected].value);
    }
    function moveSelection(delta) {
        if (!matches.length) return;
        selected = (selected + delta + matches.length) % matches.length;
        results.positionViewAtIndex(selected, ListView.Contain);
    }
    screen: barWindow.screen
    visible: reveal.retained
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-menu"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { width: menu.opened ? menu.width : 0; height: menu.opened ? menu.height : 0 }
    OverlayReveal { id: reveal; shown: menu.opened }
    onMatchesChanged: selected = 0
    function loadRequest() {
        if (!state.request || state.request.monitor !== barWindow.screen.name) return;
        payload = state.request;
        search.text = payload.initial;
        selected = 0;
        results.contentY = 0;
        Qt.callLater(() => { if (menu.opened) { if (menu.webMode && webView.item) { webView.item.reset(menu.payload.engine || ""); webView.item.focusSearch(); } else search.forceActiveFocus(); } });
    }
    Component.onCompleted: loadRequest()
    Connections {
        target: menu.state
        function onRequestChanged() { menu.loadRequest(); }
    }
    MouseArea { anchors.fill: parent; enabled: menu.opened; onClicked: menu.cancel() }
    Loader {
        id: webView
        active: menu.webMode
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -10 * (1 - reveal.progress)
        opacity: reveal.progress
        scale: 0.97 + 0.03 * reveal.progress
        enabled: menu.opened
        sourceComponent: Component {
            WebSearchContent {
                width: Math.min(620, menu.screen.width - 32)
                entries: menu.payload.items
                initialEngine: menu.payload.engine || ""
                onCancelled: menu.cancel()
                onSearched: (engine, query) => menu.state.finish(menu.payload.id, JSON.stringify({engine: engine, query: query}))
            }
        }
        onLoaded: Qt.callLater(() => { if (menu.opened && item) item.focusSearch(); })
    }
    GlassSurface {
        id: dialog
        visible: !menu.webMode
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -10 * (1 - reveal.progress)
        opacity: reveal.progress
        scale: 0.97 + 0.03 * reveal.progress
        enabled: menu.opened
        width: Math.min(620, menu.screen.width - 32)
        height: menu.inputMode ? 132 : 122 + Math.max(1, Math.min(7, menu.matches.length)) * 46
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        Text {
            x: 18; y: 12; width: parent.width - 36
            text: menu.payload.prompt
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.family: Appearance.uiFont; font.pixelSize: 12; color: Theme.muted
        }
        Text {
            x: 18; y: 40
            text: "search"; color: Theme.accent
            font.family: "Material Symbols Rounded"; font.pixelSize: 22
        }
        TextInput {
            id: search
            x: 50; y: 39; width: parent.width - 68; height: 28
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 16
            clip: true; selectByMouse: true
            verticalAlignment: TextInput.AlignVCenter
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) menu.cancel();
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) menu.accept();
                else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) menu.moveSelection(1);
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) menu.moveSelection(-1);
                else return;
                event.accepted = true;
            }
        }
        Text {
            x: 50; y: 44
            text: Language.tr("Escribe aquí…", "Type here…")
            visible: !search.text
            font.family: Appearance.uiFont; font.pixelSize: 16; color: Theme.muted
        }
        Rectangle { x: 16; y: 77; width: parent.width - 32; height: 1; color: Appearance.divider }
        ListView {
            id: results
            x: 12; y: 85; width: parent.width - 24
            height: Math.min(7, count) * 46
            visible: !menu.inputMode
            model: menu.matches
            clip: true; spacing: 2
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                id: row
                required property int index
                required property var modelData
                width: results.width; height: 44; radius: DesktopStyle.i3 ? 0 : 7
                color: mouse.containsMouse || menu.selected === index ? Appearance.selection : "transparent"
                Image {
                    id: preview
                    x: 6; y: 3; width: 62; height: 38
                    visible: !!row.modelData.icon
                    source: row.modelData.icon
                    asynchronous: true; fillMode: Image.PreserveAspectFit
                    sourceSize.width: 124; sourceSize.height: 76
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: preview.visible ? 78 : 12
                    width: parent.width - x - 12
                    text: row.modelData.label; textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.family: Appearance.uiFont; font.pixelSize: 13; color: Theme.text
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: menu.state.finish(menu.payload.id, row.modelData.value)
                }
            }
        }
        Text {
            x: 24; y: 98; width: parent.width - 48
            visible: !menu.inputMode && !menu.matches.length
            text: Language.tr("No hay coincidencias", "No matches")
            font.family: Appearance.uiFont; font.pixelSize: 13; color: Theme.muted
        }
        Text {
            x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
            text: Language.tr("Enter: elegir · ↑ ↓: recorrer · Esc: cancelar", "Enter: select · ↑ ↓: navigate · Esc: cancel")
            font.family: Appearance.uiFont; font.pixelSize: 11; color: Theme.muted
        }
    }
}
