pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/WebSearchLogic.js" as WebSearch

GlassSurface {
    id: web
    required property var entries
    property string initialEngine: ""
    property string chosenEngine: ""
    property bool choosingDefault: false
    property string savedQuery: ""
    property int selected: -1
    readonly property var defaultEngine: WebSearch.engine(entries, AppearanceSettings.webSearchEngine)
    readonly property var searchIntent: WebSearch.intent(entries, AppearanceSettings.webSearchEngine, chosenEngine, query.text)
    readonly property var activeEngine: WebSearch.engine(entries, !chosenEngine && !choosingDefault && selected >= 0 && matches[selected]
        ? matches[selected].value : searchIntent.engine)
    readonly property var matches: WebSearch.filter(entries, query.text)
    readonly property bool showList: !chosenEngine || choosingDefault
    readonly property bool canSearch: !choosingDefault && searchIntent.kind === "search"
    signal searched(string engine, string query)
    signal cancelled()

    function focusSearch() { query.forceActiveFocus(); }
    function reset(engine) {
        chosenEngine = engine;
        choosingDefault = false;
        savedQuery = "";
        query.text = "";
        selected = -1;
        results.contentY = 0;
    }
    function toggleDefault() {
        if (choosingDefault) {
            choosingDefault = false;
            query.text = savedQuery;
        } else {
            savedQuery = query.text;
            choosingDefault = true;
            query.text = "";
        }
        focusSearch();
    }
    function choose(item) {
        if (!item) return;
        if (choosingDefault) {
            if (!AppearanceSettings.ready) return;
            AppearanceSettings.setWebSearchEngine(item.value);
            if (AppearanceSettings.error) return;
            choosingDefault = false;
            query.text = savedQuery;
        } else {
            chosenEngine = item.value;
            query.text = "";
        }
        selected = -1;
        focusSearch();
    }
    function consumeKeyword() {
        if (choosingDefault || chosenEngine) return;
        const prefix = WebSearch.keywordPrefix(entries, query.text);
        if (!prefix) return;
        chosenEngine = prefix.engine;
        query.text = prefix.query;
        query.cursorPosition = query.text.length;
        selected = -1;
    }
    function submit() {
        const value = WebSearch.submission(entries, AppearanceSettings.webSearchEngine, chosenEngine, query.text);
        if (value) searched(value.engine, value.query);
    }
    function accept() {
        if (choosingDefault) choose(matches[selected >= 0 ? selected : 0]);
        else if (!chosenEngine && selected >= 0) choose(matches[selected]);
        else submit();
    }
    function move(delta) {
        if (!showList || !matches.length) return;
        selected = selected < 0 ? (delta > 0 ? 0 : matches.length - 1)
            : (selected + delta + matches.length) % matches.length;
        results.positionViewAtIndex(selected, ListView.Contain);
    }
    height: 142 + (canSearch ? 48 : 0) + (showList ? Math.min(6, matches.length) * 46 : 0)
        + (choosingDefault && !matches.length ? 36 : 0) + (AppearanceSettings.error ? 32 : 0)
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
    Component.onCompleted: reset(initialEngine)
    onMatchesChanged: selected = choosingDefault || (!chosenEngine && query.text.trim() && matches.length) ? 0 : -1

    Text {
        x: 18; y: 16; width: parent.width - defaultButton.width - 42
        text: web.choosingDefault ? Language.tr("Buscador predeterminado", "Default search engine")
            : web.chosenEngine ? Language.tr("Buscar con ", "Search with ") + (web.activeEngine?.label || "")
            : web.searchIntent.kind === "engine" ? Language.tr("Buscador: ", "Search engine: ") + (web.activeEngine?.label || "")
            : Language.tr("Buscar en la web", "Search the web")
        textFormat: Text.PlainText; elide: Text.ElideRight
        font.family: Appearance.uiFont; font.pixelSize: 12; color: Theme.muted
    }
    StatusTile {
        id: defaultButton
        anchors.right: parent.right; anchors.rightMargin: 12; y: 11
        icon: web.choosingDefault ? "arrow_back" : "settings"
        label: web.choosingDefault ? Language.tr("Volver a buscar", "Back to search")
            : Language.tr("Predeterminado: ", "Default: ") + (web.defaultEngine?.label || "Google")
        interactive: AppearanceSettings.ready
        textSize: 11
        Accessible.name: label
        onClicked: web.toggleDefault()
    }
    Text {
        x: 18; y: 52
        text: web.chosenEngine && !web.choosingDefault ? "arrow_back" : "search"
        font.family: "Material Symbols Rounded"; font.pixelSize: 22; color: Theme.accent
        MouseArea {
            anchors.fill: parent
            enabled: !!web.chosenEngine && !web.choosingDefault
            cursorShape: Qt.PointingHandCursor
            onClicked: { web.chosenEngine = ""; web.focusSearch(); }
        }
    }
    TextInput {
        id: query
        objectName: "web-search-query"
        x: 50; y: 48; width: parent.width - 68; height: 30
        color: Theme.text
        font.family: Appearance.uiFont; font.pixelSize: 16
        clip: true; selectByMouse: true
        verticalAlignment: TextInput.AlignVCenter
        onTextEdited: web.consumeKeyword()
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                if (web.choosingDefault) web.toggleDefault(); else web.cancelled();
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) web.accept();
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) web.move(1);
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) web.move(-1);
            else return;
            event.accepted = true;
        }
    }
    Text {
        x: 50; y: 54
        visible: !query.text
        text: web.choosingDefault ? Language.tr("Filtrar buscadores…", "Filter search engines…")
            : web.chosenEngine ? Language.tr("Escribe una consulta…", "Type a query…")
            : Language.tr("Escribe una consulta o elige un buscador…", "Type a query or choose a search engine…")
        font.family: Appearance.uiFont; font.pixelSize: 14; color: Theme.muted
    }
    Rectangle { x: 16; y: 90; width: parent.width - 32; height: 1; color: Appearance.divider }
    Rectangle {
        id: searchAction
        x: 12; y: 100; width: parent.width - 24; height: 44; radius: DesktopStyle.i3 ? 0 : 7
        visible: web.canSearch
        color: actionMouse.containsMouse ? Appearance.hover : Appearance.selection
        Text {
            x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 24
            text: Language.tr("Buscar con ", "Search with ") + (web.activeEngine?.label || "") + ": " + web.searchIntent.query
            textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: Appearance.uiFont; font.pixelSize: 13; color: Theme.text
        }
        MouseArea {
            id: actionMouse
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: web.submit()
        }
    }
    ListView {
        id: results
        x: 12; y: web.canSearch ? 148 : 100; width: parent.width - 24
        height: Math.min(6, count) * 46
        visible: web.showList
        model: web.matches
        clip: true; spacing: 2
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: Rectangle {
            id: row
            required property int index
            required property var modelData
            width: results.width; height: 44; radius: DesktopStyle.i3 ? 0 : 7
            color: rowMouse.containsMouse || web.selected === index ? Appearance.selection : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: row.modelData.value + " · " + row.modelData.label
            SearchFileIcon {
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 24; height: 24; glyphSize: 22
                item: ({icon: "language", logo: true, iconFile: (!Appearance.light && row.modelData.iconFileOnDark) || row.modelData.iconFile || ""})
            }
            Text {
                x: 40; anchors.verticalCenter: parent.verticalCenter; width: 56
                text: "[" + row.modelData.value + "]"
                font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                color: Theme.accent
            }
            Text {
                x: 100; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 136
                text: row.modelData.label; textFormat: Text.PlainText
                font.family: Appearance.uiFont; font.pixelSize: 13; color: Theme.text
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                visible: web.choosingDefault && row.modelData.value === web.defaultEngine?.value
                text: "check"; font.family: "Material Symbols Rounded"; font.pixelSize: 18; color: Theme.accent
            }
            MouseArea {
                id: rowMouse
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: web.choose(row.modelData)
            }
        }
    }
    Text {
        x: 24; y: 106; visible: web.choosingDefault && !web.matches.length
        text: Language.tr("No hay buscadores con ese nombre", "No search engines with that name")
        font.family: Appearance.uiFont; font.pixelSize: 12; color: Theme.muted
    }
    Text {
        x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 30
        visible: !!AppearanceSettings.error
        text: Language.t(AppearanceSettings.error)
        color: Theme.red; font.family: Appearance.uiFont; font.pixelSize: 11
    }
    Text {
        x: 18; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        text: web.choosingDefault ? Language.tr("Elige el buscador que se usará por defecto", "Choose the default search engine")
            : web.chosenEngine ? Language.tr("Enter: buscar · Esc: cancelar", "Enter: search · Esc: cancel")
            : Language.tr("Código + espacio: elegir motor · Enter: continuar · Esc: cancelar", "Code + space: choose engine · Enter: continue · Esc: cancel")
        font.family: Appearance.uiFont; font.pixelSize: 11; color: Theme.muted
    }
}
