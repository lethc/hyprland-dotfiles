pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// NOTE: this must stay a focusable PanelWindow, NOT a PopupWindow with
// grabFocus. An xdg_popup grab needs an input serial from an event on the
// parent bar, so opening via IPC keybind (no prior click/hover on the bar)
// fails with "Failed to create grabbing popup". Layer-shell Exclusive
// keyboard focus needs no input serial.
PanelWindow {
    id: launcher

    property bool opened: false
    property bool allApps: false
    required property var barWindow
    required property var dockState
    readonly property var matches: searching ? state.results(search.text) : state.pinnedApps
    required property var resolveIcon
    readonly property bool searching: search.text.trim().length > 0 || allApps
    property int selected: 0
    readonly property int pinnedColumns: 7
    required property var state

    function icon(app) {
        if (app.icon.startsWith("/"))
            return "file://" + app.icon;
        return resolveIcon(app.icon || app.id);
    }
    function moveSelection(delta) {
        appMenu.visible = false;
        const count = matches.length;
        if (!count)
            return;
        selected = (selected + delta + count) % count;
        if (searching)
            results.positionViewAtIndex(selected, ListView.Contain);
        else
            pins.positionViewAtIndex(selected, ListView.Contain);
    }
    function openAppMenu(app, source, x, y) {
        const point = source.mapToItem(launcher.contentItem, x, y);
        appMenu.open(app, point.x, point.y);
        search.forceActiveFocus();
    }
    function launch(app) {
        opened = false;
        state.launch(app);
    }

    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    screen: barWindow.screen
    visible: reveal.retained
    mask: Region {
        width: launcher.opened ? launcher.width : 0
        height: launcher.opened ? launcher.height : 0
    }
    OverlayReveal {
        id: reveal
        shown: launcher.opened
    }

    onMatchesChanged: selected = 0
    onOpenedChanged: {
        appMenu.visible = false;
        if (opened) {
            search.text = "";
            allApps = false;
            selected = 0;
            pins.contentX = 0;
            Qt.callLater(() => { if (launcher.opened) search.forceActiveFocus(); });
        }
    }

    anchors {
        bottom: true
        left: true
        right: true
        top: true
    }
    // Click-outside-to-close (replaces grabFocus auto-dismiss).
    MouseArea {
        anchors.fill: parent
        enabled: launcher.opened

        onClicked: launcher.opened = false
    }
    GlassSurface {
        id: dialog

        anchors.centerIn: parent
        anchors.verticalCenterOffset: -10 * (1 - reveal.progress)
        opacity: reveal.progress
        scale: 0.97 + 0.03 * reveal.progress
        transformOrigin: Item.Center
        enabled: launcher.opened
        border.color: Appearance.hairline
        color: Appearance.panel
        height: 160 + (launcher.searching ? Math.min(launcher.matches.length, 6) * 46 + (launcher.matches.length ? 8 : 48) : 0)
        radius: 14
        width: Math.min(560, launcher.barWindow.screen.width - 32)

        Row {
            spacing: 10
            x: 18
            y: 14

            Text {
                color: Theme.accent
                font.family: "Material Symbols Rounded"
                font.pixelSize: 22
                text: "search"
            }
            Item {
                height: 26
                width: dialog.width - 142

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.muted
                    font.family: "Google Sans Flex"
                    font.pixelSize: 14
                    text: Language.t("Buscar aplicaciones…")
                    visible: search.text.length === 0
                }
                TextInput {
                    id: search
                    objectName: "launcher-search"

                    anchors.fill: parent
                    clip: true
                    color: Theme.text
                    focus: true
                    font.family: "Google Sans Flex"
                    font.pixelSize: 14
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter

                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            if (appMenu.visible)
                                appMenu.visible = false;
                            else
                                launcher.opened = false;
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                            const backwards = event.key === Qt.Key_Backtab || !!(event.modifiers & Qt.ShiftModifier);
                            launcher.moveSelection(backwards ? -1 : 1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            launcher.launch(launcher.matches[launcher.selected]);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up || (!launcher.searching && (event.key === Qt.Key_Left || event.key === Qt.Key_Right))) {
                            const delta = event.key === Qt.Key_Down || event.key === Qt.Key_Right ? 1 : -1;
                            launcher.moveSelection(delta);
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                            const app = launcher.matches[launcher.selected];
                            if (app)
                                launcher.state.togglePin(app);
                            event.accepted = true;
                        }
                    }
                    onTextChanged: launcher.selected = 0
                }
            }
            Rectangle {
                color: browse.containsMouse ? Appearance.hover : Appearance.control
                height: 26
                radius: 5
                width: 64

                Text {
                    anchors.centerIn: parent
                    color: browse.containsMouse ? Theme.selectionInk : Theme.accent
                    font.family: "Google Sans Flex"
                    font.pixelSize: 11
                    text: launcher.allApps ? "Fijadas" : "Todas"
                }
                MouseArea {
                    id: browse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

                    onClicked: {
                        launcher.allApps = !launcher.allApps;
                        search.forceActiveFocus();
                    }
                }
            }
        }
        Rectangle {
            color: Appearance.divider
            height: 1
            width: parent.width - 32
            x: 16
            y: 51
        }
        ListView {
            id: pins
            objectName: "launcher-pins"

            clip: true
            height: 72
            model: launcher.state.pinnedApps
            orientation: ListView.Horizontal
            spacing: 8
            width: parent.width - 32
            x: 16
            y: 60
            onCountChanged: if (count <= launcher.pinnedColumns)
                contentX = 0

            ScrollBar.horizontal: ScrollBar {
                id: pinnedScroll
                objectName: "launcher-pins-scrollbar"
                policy: pins.count > launcher.pinnedColumns ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                height: 6
                minimumSize: 0.1
                padding: 0
                contentItem: Rectangle {
                    implicitHeight: 6
                    radius: 3
                    color: pinnedScroll.pressed || pinnedScroll.hovered ? Theme.accent : Theme.border
                }
                background: Rectangle {
                    radius: 3
                    color: Appearance.control
                }
            }

            delegate: Rectangle {
                id: pin

                required property int index
                required property var modelData

                color: pinMouse.pressed ? Appearance.pressed : pinMouse.containsMouse || (!launcher.searching && launcher.selected === index) ? Appearance.selection : "transparent"
                height: 68
                radius: 8
                width: Math.max(1, (pins.width - (launcher.pinnedColumns - 1) * pins.spacing) / launcher.pinnedColumns)

                Behavior on color {
                    ColorAnimation {
                        duration: 100
                    }
                }

                AppIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    fillMode: Image.PreserveAspectFit
                    height: width
                    iconSource: launcher.icon(pin.modelData)
                    width: Math.min(36, pin.width - 8)
                    y: 6
                }
                Text {
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: "Google Sans Flex"
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    text: pin.modelData.name
                    width: parent.width - 6
                    x: 3
                    y: 48
                }
                MouseArea {
                    id: pinMouse

                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

                    onClicked: event => {
                        if (event.button === Qt.RightButton)
                            launcher.openAppMenu(pin.modelData, pinMouse, event.x, event.y);
                        else
                            launcher.launch(pin.modelData);
                    }
                }
            }
        }
        Text {
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 12
            text: Language.t("Busca una aplicación y pulsa el botón para fijarla aquí.")
            visible: launcher.state.pinnedApps.length === 0
            x: 20
            y: 86
        }
        ListView {
            id: results
            objectName: "launcher-results"

            clip: true
            height: Math.min(count, 6) * 46
            model: launcher.searching ? launcher.matches : []
            spacing: 2
            visible: launcher.searching
            width: parent.width - 32
            x: 16
            y: 132

            delegate: Rectangle {
                id: result

                required property int index
                required property var modelData

                color: launchMouse.pressed ? Appearance.pressed : launchMouse.containsMouse || launcher.selected === index ? Appearance.selection : "transparent"
                height: 44
                radius: 7
                width: ListView.view.width

                Behavior on color {
                    ColorAnimation {
                        duration: 100
                    }
                }

                AppIcon {
                    fillMode: Image.PreserveAspectFit
                    height: 32
                    iconSource: launcher.icon(result.modelData)
                    width: 32
                    x: 10
                    y: 6
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: "Google Sans Flex"
                    font.pixelSize: 13
                    text: result.modelData.name
                    width: parent.width - 110
                    x: 54
                }
                MouseArea {
                    id: launchMouse

                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    anchors.fill: parent
                    anchors.rightMargin: 44
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

                    onClicked: event => {
                        if (event.button === Qt.RightButton)
                            launcher.openAppMenu(result.modelData, launchMouse, event.x, event.y);
                        else
                            launcher.launch(result.modelData);
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    color: pinButton.pressed ? Theme.pressed : pinButton.containsMouse ? Theme.accent : "transparent"
                    height: 28
                    radius: 6
                    width: 28
                    y: 8

                    Text {
                        anchors.centerIn: parent
                        color: pinButton.containsMouse || pinButton.pressed ? Theme.onAccent : Theme.accent
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        font.variableAxes: ({
                                "FILL": launcher.state.isPinned(result.modelData) ? 1 : 0
                            })
                        text: "keep"
                    }
                    MouseArea {
                        id: pinButton

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: launcher.state.togglePin(result.modelData)
                    }
                }
            }
        }
        Text {
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 13
            text: Language.t("No se encontraron aplicaciones")
            visible: launcher.searching && launcher.matches.length === 0
            x: 20
            y: 155
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 11
            text: launcher.state.error || Language.t("Enter: abrir · Tab/Mayús+Tab: mover · Clic derecho: fijar en launcher/dock")
            x: 18
        }
    }
    MouseArea {
        anchors.fill: parent
        visible: appMenu.visible
        z: 30
        onClicked: {
            appMenu.visible = false;
            search.forceActiveFocus();
        }
    }
    LauncherAppMenu {
        id: appMenu
        boundsItem: launcher.contentItem
        launcherState: launcher.state
        dockState: launcher.dockState
        z: 31
    }
}
