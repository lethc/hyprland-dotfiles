pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/LaunchpadLogic.js" as Logic

PanelWindow {
    id: launchpad
    required property var barWindow
    required property var state
    required property var resolveIcon
    property bool opened: false
    readonly property var apps: query.text.trim() ? state.results(query.text)
        : state.apps.slice().sort((a, b) => a.name.localeCompare(b.name));
    function launch(app) {
        if (!app || !opened) return;
        opened = false;
        state.launch(app);
    }
    function icon(app) { return app.icon?.startsWith("/") ? "file://" + app.icon : resolveIcon(app.icon || app.id); }
    function key(event) {
        const direction = ({[Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up",
            [Qt.Key_Down]: "down", [Qt.Key_PageUp]: "previous", [Qt.Key_PageDown]: "next"})[event.key];
        if (event.key === Qt.Key_Escape) opened = false;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) launch(apps[grid.currentIndex]);
        else if (direction) {
            grid.currentIndex = Logic.move(grid.currentIndex, direction, grid.columns, apps.length);
            if (grid.currentIndex >= 0) grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
        } else return;
        event.accepted = true;
    }
    onOpenedChanged: if (opened) {
        query.text = "";
        grid.currentIndex = 0;
        grid.positionViewAtBeginning();
        Qt.callLater(() => query.forceActiveFocus());
    }
    screen: barWindow.screen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell-launchpad"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: reveal.retained
    mask: Region { width: launchpad.opened ? launchpad.width : 0; height: launchpad.opened ? launchpad.height : 0 }
    OverlayReveal { id: reveal; shown: launchpad.opened }
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, .94)
        opacity: reveal.progress
        MouseArea { anchors.fill: parent; onClicked: launchpad.opened = false }
    }
    Item {
        id: content
        width: Math.min(1280, parent.width - 80)
        height: parent.height - y - 40
        x: (parent.width - width) / 2
        y: launchpad.barWindow.height + 28 + 10 * (1-reveal.progress)
        opacity: reveal.progress
        scale: .98 + .02 * reveal.progress
        enabled: launchpad.opened
        Text {
            text: Language.tr("Aplicaciones", "Applications")
            color: Theme.text
            font.family: "Google Sans Flex"; font.pixelSize: 22; font.bold: true
        }
        Text {
            anchors.right: close.left; anchors.rightMargin: 16; y: 8
            text: launchpad.apps.length + (launchpad.apps.length === 1 ? Language.tr(" aplicación", " application") : Language.tr(" aplicaciones", " applications"))
            color: Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 12
        }
        ChoiceChip { id: close; anchors.right: parent.right; width: 28; text: "×"; onClicked: launchpad.opened = false }
        Rectangle {
            y: 48; width: Math.min(500, parent.width); height: 46
            anchors.horizontalCenter: parent.horizontalCenter
            color: Appearance.control; radius: 14
            Text {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                text: "search"; color: Theme.muted
                font.family: "Material Symbols Rounded"; font.pixelSize: 23
            }
            TextField {
                id: query
                x: 48; y: 0; width: parent.width - 60; height: parent.height
                padding: 0
                placeholderText: Language.tr("Buscar aplicaciones…", "Search applications…")
                placeholderTextColor: Theme.muted
                color: Theme.text; selectionColor: Appearance.selection; selectedTextColor: Theme.text
                font.family: "Google Sans Flex"; font.pixelSize: 16
                background: Item {}
                Keys.onPressed: event => launchpad.key(event)
                onTextChanged: { grid.currentIndex = 0; grid.positionViewAtBeginning(); }
            }
        }
        GridView {
            id: grid
            readonly property int columns: Logic.columns(width)
            x: 0; y: 120; width: parent.width; height: parent.height - y
            cellWidth: width / columns
            cellHeight: launchpad.height < 850 ? 120 : 140
            model: launchpad.apps
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 120
            keyNavigationEnabled: false
            ScrollBar.vertical: ScrollBar {
                width: 4; policy: ScrollBar.AsNeeded
                contentItem: Rectangle { implicitWidth: 4; radius: 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                background: Item {}
            }
            delegate: Rectangle {
                id: tile
                required property var modelData
                required property int index
                objectName: "launchpad-app-" + modelData.id
                width: grid.cellWidth - 12; height: grid.cellHeight - 10
                radius: 16
                color: hover.containsMouse ? Appearance.hover : grid.currentIndex === index ? Appearance.selection : "transparent"
                Accessible.name: modelData.name
                Accessible.role: Accessible.Button
                Accessible.onPressAction: launchpad.launch(modelData)
                AppIcon {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 12
                    width: 60; height: 60
                    iconSource: launchpad.icon(tile.modelData)
                }
                Text {
                    x: 8; y: 82; width: parent.width - 16
                    text: tile.modelData.name
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    color: Theme.text
                    font.family: "Google Sans Flex"; font.pixelSize: 12
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: launchpad.launch(tile.modelData)
                }
            }
        }
        Text {
            anchors.centerIn: grid
            visible: !launchpad.apps.length
            text: Language.tr("No hay aplicaciones que coincidan", "No matching applications")
            color: Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 14
        }
    }
}
