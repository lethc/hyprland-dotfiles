pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../widgets"

// Today's TickTick tasks, docked under the bar's right end. Same overlay
// pattern as QuickSettings: fullscreen transparent layer with Exclusive
// keyboard, a click-outside catcher and a right-docked dialog.
PanelWindow {
    id: panel
    required property var barWindow
    required property var store
    property bool opened: false
    property string editingId: ""
    property string projectId: ""
    property bool projectsOpen: false

    readonly property var overdue: store.tasks.filter(t => t.overdue)
    readonly property var current: store.tasks.filter(t => !t.overdue)
    readonly property string projectName: {
        const found = store.projects.find(p => p.id === projectId);
        return found ? found.name : Language.tr("Bandeja de entrada", "Inbox");
    }

    function open() {
        if (opened)
            return;
        opened = true;
        store.refresh();
        Qt.callLater(() => titleField.forceActiveFocus());
    }
    function close() {
        opened = false;
        editingId = "";
        projectsOpen = false;
    }
    function toggle() { opened ? close() : open(); }
    function handleEscape() {
        if (projectsOpen)
            projectsOpen = false;
        else if (editingId)
            editingId = "";
        else
            close();
    }
    function create() {
        const title = titleField.text.trim(), time = timeField.text.trim();
        titleField.invalid = !title;
        timeField.invalid = time !== "" && !/^([01]?\d|2[0-3]):[0-5]\d$/.test(time);
        if (titleField.invalid || timeField.invalid)
            return;
        const payload = {title};
        if (time) payload.time = time;
        if (projectId) payload.projectId = projectId;
        store.mutate("create", payload);
        titleField.text = "";
        timeField.text = "";
        titleField.forceActiveFocus();
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-ticktick"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: reveal.retained
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    mask: Region {
        x: 0
        y: DesktopStyle.bottom ? 0 : panel.barWindow.height
        width: panel.opened ? panel.width : 0
        height: panel.opened ? panel.height - panel.barWindow.height : 0
    }

    OverlayReveal {
        id: reveal
        shown: panel.opened
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: panel.handleEscape()
        MouseArea {
            anchors.fill: parent
            onClicked: panel.close()
        }
        GlassSurface {
            id: dialog
            width: 380
            height: Math.min(content.implicitHeight + 28, panel.height - panel.barWindow.height - 28)
            x: panel.width - width - 14
            y: (DesktopStyle.bottom ? 14 : panel.barWindow.height + 14) - (1 - reveal.progress) * 10
            opacity: reveal.progress
            // Swallow clicks so they never reach the outside catcher.
            MouseArea {
                anchors.fill: parent
                onClicked: panel.projectsOpen = false
            }
            ColumnLayout {
                id: content
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                // Header.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: "task_alt"
                        color: Theme.accent
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 22
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: Language.tr("Hoy", "Today")
                            color: Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: panel.store.now.toLocaleDateString(Language.locale, Language.tr("dddd, d 'de' MMMM", "dddd, d MMMM"))
                                + (panel.store.tasks.length ? " · " + panel.store.tasks.length + " " + Language.tr(panel.store.tasks.length === 1 ? "tarea" : "tareas", panel.store.tasks.length === 1 ? "task" : "tasks") : "")
                            color: Theme.muted
                            font.family: "Google Sans Flex"
                            font.pixelSize: 11
                        }
                    }
                    BarTile {
                        id: refreshTile
                        icon: "sync"
                        interactive: !panel.store.loading
                        tooltipText: Language.tr("Actualizar", "Refresh")
                        opacity: panel.store.busy ? .5 : 1
                        onClicked: panel.store.refresh()
                        RotationAnimation on rotation {
                            running: panel.store.loading
                            from: 0
                            to: -360
                            duration: 900
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) refreshTile.rotation = 0
                        }
                    }
                    BarTile {
                        icon: "close"
                        interactive: true
                        tooltipText: Language.tr("Cerrar", "Close")
                        onClicked: panel.close()
                    }
                }

                // Quick add.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    enabled: panel.store.connected
                    TaskField {
                        id: titleField
                        Layout.fillWidth: true
                        placeholder: Language.tr("Nueva tarea para hoy…", "New task for today…")
                        onAccepted: panel.create()
                        onEscaped: panel.handleEscape()
                    }
                    TaskField {
                        id: timeField
                        Layout.preferredWidth: 72
                        placeholder: "HH:MM"
                        onAccepted: panel.create()
                        onEscaped: panel.handleEscape()
                    }
                    DesktopButton {
                        text: "+"
                        primary: true
                        implicitHeight: 30
                        implicitWidth: 30
                        onClicked: panel.create()
                    }
                }
                Rectangle {
                    id: projectChip
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: chipRow.implicitWidth + 16
                    radius: 11
                    color: chipMouse.containsMouse || panel.projectsOpen ? Appearance.hover : Appearance.control
                    visible: panel.store.connected
                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "list"
                            color: Theme.muted
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.projectName
                            color: Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 11
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: panel.projectsOpen ? "expand_less" : "expand_more"
                            color: Theme.muted
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                        }
                    }
                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.projectsOpen = !panel.projectsOpen
                    }
                }

                // Errors.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: errorText.implicitHeight + 14
                    visible: !!(panel.store.error || panel.store.partialError)
                    radius: Appearance.controlRadius
                    color: Theme.alpha(Theme.red, .14)
                    Text {
                        id: errorText
                        anchors.fill: parent
                        anchors.margins: 7
                        text: panel.store.error || panel.store.partialError
                        color: Theme.text
                        wrapMode: Text.Wrap
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                    }
                }

                // Task list.
                Flickable {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: Math.min(rows.implicitHeight, 460)
                    Layout.minimumHeight: Math.min(rows.implicitHeight, 60)
                    contentHeight: rows.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: rows
                        width: list.width
                        spacing: 2
                        Section {
                            label: Language.tr("Vencidas", "Overdue")
                            visible: panel.overdue.length > 0
                            ink: Theme.red
                        }
                        Repeater {
                            model: panel.overdue
                            delegate: row
                        }
                        Section {
                            label: Language.tr("Hoy", "Today")
                            visible: panel.overdue.length > 0 && panel.current.length > 0
                        }
                        Repeater {
                            model: panel.current
                            delegate: row
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 18
                            Layout.bottomMargin: 18
                            visible: !panel.store.tasks.length
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: panel.store.loading && !panel.store.fetchedAt ? Language.tr("Cargando tareas…", "Loading tasks…")
                                : !panel.store.connected ? Language.tr("Conecta TickTick en Tintero para ver tus tareas", "Connect TickTick in Tintero to see your tasks")
                                : Language.tr("Nada pendiente para hoy", "Nothing due today")
                            color: Theme.muted
                            font.family: "Google Sans Flex"
                            font.pixelSize: 13
                        }
                    }
                }

                // Footer.
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: Theme.muted
                    font.family: "Google Sans Flex"
                    font.pixelSize: 11
                    text: (panel.store.next ? Language.tr("Siguiente: ", "Next: ") + panel.store.next.time + " · " + panel.store.next.title + "   " : "")
                        + (panel.store.saving ? Language.tr("Guardando…", "Saving…")
                        : panel.store.fetchedAt ? Language.tr("Actualizado ", "Updated ") + Qt.formatTime(new Date(panel.store.fetchedAt), "HH:mm") : "")
                }
            }

            // Project dropdown, above the list.
            GlassSurface {
                visible: panel.projectsOpen
                x: projectChip.mapToItem(dialog, 0, 0).x
                y: projectChip.mapToItem(dialog, 0, 0).y + projectChip.height + 4
                z: 10
                width: 240
                height: Math.min(projectList.contentHeight + 12, 260)
                radius: 12
                ListView {
                    id: projectList
                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    model: [{id: "", name: Language.tr("Bandeja de entrada", "Inbox")}].concat(panel.store.projects)
                    delegate: Rectangle {
                        id: option
                        required property var modelData
                        width: ListView.view.width
                        height: 28
                        radius: 8
                        color: optionMouse.containsMouse ? Appearance.hover : panel.projectId === modelData.id ? Appearance.selection : "transparent"
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            text: option.modelData.name
                            elide: Text.ElideRight
                            color: Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: optionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                panel.projectId = option.modelData.id;
                                panel.projectsOpen = false;
                                titleField.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: row
        TaskRow {
            required property var modelData
            Layout.fillWidth: true
            task: modelData
            store: panel.store
            editing: panel.editingId === modelData.id
            onEditRequested: id => panel.editingId = id
            onCloseRequested: panel.editingId = ""
        }
    }
    component Section: Text {
        property string label
        property color ink: Theme.muted
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.leftMargin: 8
        text: label.toUpperCase()
        color: ink
        font.family: "Google Sans Flex"
        font.pixelSize: 10
        font.weight: Font.DemiBold
        font.letterSpacing: 0.8
    }
}
