pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../../core"
import "../../widgets"
import "TaskTime.js" as TaskTime

// Today's TickTick tasks, docked under the bar's right end. Same overlay
// pattern as QuickSettings: fullscreen transparent layer with Exclusive
// keyboard, a click-outside catcher and a right-docked dialog.
PanelWindow {
    id: panel
    required property var barWindow
    required property var store
    property bool opened: false
    readonly property bool retained: reveal.retained
    property string editingId: ""
    property string projectId: ""
    property bool projectsOpen: false
    property bool remindersOpen: false
    // Keyboard navigation of the task list.
    readonly property var ordered: overdue.concat(current)
    property int focusIndex: 0
    property string armedDeleteId: ""
    readonly property bool listFocused: listKeys.activeFocus
    readonly property var projectChoices: [{id: "", name: Language.tr("Bandeja de entrada", "Inbox")}].concat(store.projects)
    onOrderedChanged: focusIndex = Math.max(0, Math.min(focusIndex, ordered.length - 1))
    // Until the picker is touched a timed task gets "on time" by default.
    property bool remindersTouched: false
    // Empty time = all-day; a half-typed time must not flip it back and forth.
    readonly property bool quickAllDay: timeField.text.trim() === ""
    readonly property var quickReminders: remindersTouched ? reminderPicker.offsets : quickAllDay ? [] : [0]
    // Token form: shown on first run / rejected token, or opened from the key button.
    property bool tokenFormOpen: false
    readonly property bool showToken: store.needsToken || tokenFormOpen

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
        Qt.callLater(panel.focusInput);
    }
    function focusInput() {
        (showToken ? tokenField : titleField).forceActiveFocus();
    }
    function submitToken() {
        const token = tokenField.text.trim();
        tokenField.invalid = !token || /\s/.test(token);
        if (tokenField.invalid)
            return;
        tokenField.text = "";  // Do not keep the secret in the input.
        store.connect(token);
    }
    function openReminders() {
        projectsOpen = false;
        if (!remindersTouched) {
            reminderPicker.offsets = quickReminders;
            remindersTouched = true;
        }
        remindersOpen = true;
    }
    function stepProject(step) {
        const ids = projectChoices.map(p => p.id);
        const index = Math.max(0, Math.min(ids.length - 1, ids.indexOf(projectId) + step));
        projectId = ids[index];
        projectsOpen = true;
        projectList.positionViewAtIndex(index, ListView.Contain);
    }
    function focusList() {
        if (!ordered.length)
            return false;
        listKeys.forceActiveFocus();
        return true;
    }
    function ensureVisible(item) {
        const top = item.mapToItem(rows, 0, 0).y;
        if (top < list.contentY)
            list.contentY = top;
        else if (top + item.height > list.contentY + list.height)
            list.contentY = top + item.height - list.height;
    }
    function listKey(event) {
        const task = ordered[focusIndex];
        if (event.key === Qt.Key_Down) {
            focusIndex = Math.min(ordered.length - 1, focusIndex + 1);
        } else if (event.key === Qt.Key_Up) {
            if (focusIndex === 0)
                titleField.forceActiveFocus();
            else
                focusIndex--;
        } else if (event.key === Qt.Key_Home) {
            focusIndex = 0;
        } else if (event.key === Qt.Key_End) {
            focusIndex = ordered.length - 1;
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && task) {
            editingId = task.id;
        } else if (event.key === Qt.Key_Space && task) {
            store.mutate("complete", {id: task.id, projectId: task.projectId});
        } else if (event.key === Qt.Key_Delete && task) {
            if (armedDeleteId === task.id) {
                armedDeleteId = "";
                store.mutate("delete", {id: task.id, projectId: task.projectId});
            } else {
                armedDeleteId = task.id;
            }
            event.accepted = true;
            return;
        } else if (event.key === Qt.Key_Escape) {
            handleEscape();
        } else {
            return;
        }
        armedDeleteId = "";
        event.accepted = true;
    }
    function close() {
        opened = false;
        tokenFormOpen = false;
        tokenField.text = "";
        editingId = "";
        projectsOpen = false;
        remindersOpen = false;
    }
    function draft() {
        return {
            title: titleField.text,
            time: timeField.text,
            projectId: projectId,
            remindersTouched: remindersTouched,
            offsets: reminderPicker.offsets,
            sticky: reminderPicker.sticky
        };
    }

    function restoreDraft(draft) {
        if (!draft)
            return;
        titleField.text = draft.title;
        timeField.text = draft.time;
        projectId = draft.projectId;
        remindersTouched = draft.remindersTouched;
        reminderPicker.offsets = draft.offsets;
        reminderPicker.sticky = draft.sticky;
    }
    function handleEscape() {
        if (tokenFormOpen && !store.needsToken) {
            tokenFormOpen = false;
            Qt.callLater(focusInput);
        } else if (projectsOpen)
            projectsOpen = false;
        else if (remindersOpen)
            remindersOpen = false;
        else if (editingId)
            editingId = "";
        else
            close();
    }
    function create() {
        const title = titleField.text.trim(), time = TaskTime.parse(timeField.text);
        titleField.invalid = !title;
        timeField.invalid = time === null;
        if (titleField.invalid || timeField.invalid)
            return;
        const payload = {title, reminders: quickReminders};
        if (time) payload.time = time;
        if (projectId) payload.projectId = projectId;
        store.mutate("create", payload, {sticky: reminderPicker.sticky});
        titleField.text = "";
        timeField.text = "";
        reminderPicker.offsets = [];
        reminderPicker.sticky = false;
        remindersTouched = false;
        remindersOpen = false;
        titleField.forceActiveFocus();
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-ticktick"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: retained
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

    onShowTokenChanged: if (opened) Qt.callLater(focusInput)
    Connections {
        target: panel.store
        // A successful connect clears needsToken and closes a manual form.
        function onConnectingChanged() {
            if (!panel.store.connecting && !panel.store.connectError)
                panel.tokenFormOpen = false;
        }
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
            height: Math.min(Math.max(content.implicitHeight + 28, panel.projectsOpen ? projectMenu.y + projectMenu.height + 14 : 0),
                panel.height - panel.barWindow.height - 28)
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
                x: 14
                y: 14
                width: parent.width - 28
                height: Math.min(implicitHeight, parent.height - 28)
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
                            font.family: Appearance.uiFont
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: panel.store.now.toLocaleDateString(Language.locale, Language.tr("dddd, d 'de' MMMM", "dddd, d MMMM"))
                                + (panel.store.tasks.length ? " · " + panel.store.tasks.length + " " + Language.tr(panel.store.tasks.length === 1 ? "tarea" : "tareas", panel.store.tasks.length === 1 ? "task" : "tasks") : "")
                            color: Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                        }
                    }
                    BarTile {
                        icon: "key"
                        interactive: !panel.store.needsToken
                        emphasized: panel.showToken
                        tooltipText: Language.tr("Cambiar token de TickTick", "Change TickTick token")
                        onClicked: panel.tokenFormOpen = !panel.tokenFormOpen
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

                // Token form (first run, rejected token or key button).
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: panel.showToken
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: panel.store.needsToken ? Language.tr("Conecta tu cuenta de TickTick", "Connect your TickTick account")
                            : Language.tr("Cambiar el token de TickTick", "Change the TickTick token")
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: Language.tr("En TickTick web abre Ajustes → Cuenta → API Token, crea un token con lectura y escritura y pégalo aquí. Se guarda en el llavero del sistema y lo comparten Neovim y Obsidian (inkwell).",
                            "In TickTick web open Settings → Account → API Token, create a read/write token and paste it here. It is kept in the system keyring, shared with Neovim and Obsidian (inkwell).")
                        color: Theme.muted
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        TaskField {
                            id: tokenField
                            Layout.fillWidth: true
                            placeholder: Language.tr("Token de API", "API token")
                            input.echoMode: TextInput.Password
                            input.inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                            enabled: !panel.store.connecting
                            onAccepted: panel.submitToken()
                            onEscaped: panel.handleEscape()
                        }
                        DesktopButton {
                            text: panel.store.connecting ? Language.tr("Comprobando…", "Checking…") : Language.tr("Conectar", "Connect")
                            primary: true
                            implicitHeight: 30
                            enabled: !panel.store.connecting
                            onClicked: panel.submitToken()
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        wrapMode: Text.Wrap
                        text: panel.store.connectError
                        color: Theme.red
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                }

                // Quick add.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !panel.showToken
                    TaskField {
                        id: titleField
                        Layout.fillWidth: true
                        placeholder: Language.tr("Nueva tarea para hoy…", "New task for today…")
                        nextItem: timeField.input
                        previousItem: panel.ordered.length ? listKeys : reminderChip
                        onDownPressed: panel.focusList()
                        onAccepted: panel.create()
                        onEscaped: panel.handleEscape()
                    }
                    TaskField {
                        id: timeField
                        Layout.preferredWidth: 92
                        placeholder: "8:00 PM"
                        nextItem: addButton
                        previousItem: titleField.input
                        onAccepted: panel.create()
                        onTextChanged: invalid = false
                        onEscaped: panel.handleEscape()
                    }
                    DesktopButton {
                        id: addButton
                        text: "+"
                        primary: true
                        implicitHeight: 30
                        implicitWidth: 30
                        focusPolicy: Qt.StrongFocus
                        KeyNavigation.tab: projectChip
                        KeyNavigation.backtab: timeField.input
                        Keys.onReturnPressed: panel.create()
                        Keys.onEnterPressed: panel.create()
                        Keys.onEscapePressed: panel.handleEscape()
                        onClicked: panel.create()
                        // Keyboard focus: the accent border vanishes on the accent
                        // fill, so draw a contrasting ring outside the button.
                        scale: activeFocus ? 1.08 : 1
                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -4
                            radius: DesktopStyle.i3 ? 0 : (Appearance.controlRadius + 4)
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.text
                            visible: addButton.activeFocus
                        }
                    }
                }
                // How to write the optional time; shown while it matters.
                Text {
                    Layout.fillWidth: true
                    visible: !panel.showToken && (timeField.input.activeFocus || timeField.invalid)
                    wrapMode: Text.Wrap
                    text: (timeField.invalid ? Language.tr("Hora no válida. ", "Invalid time. ") : "")
                        + Language.tr("Hora opcional: 8:00 AM para la mañana, 8:00 PM para la noche (o 20:00). Sin hora, la tarea es para todo el día.",
                            "Optional time: 8:00 AM for the morning, 8:00 PM for the evening (or 20:00). Without a time the task lasts all day.")
                    color: timeField.invalid ? Theme.red : Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 11
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: !panel.showToken
                Rectangle {
                    id: projectChip
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: chipRow.implicitWidth + 16
                    radius: DesktopStyle.i3 ? 0 : 11
                    color: chipMouse.containsMouse || panel.projectsOpen ? Appearance.hover : Appearance.control
                    visible: !panel.showToken
                    // Keyboard: Up/Down pick the list, Enter/Space show or hide it.
                    border.width: activeFocus ? 2 : 0
                    border.color: Theme.text
                    KeyNavigation.tab: reminderChip
                    KeyNavigation.backtab: addButton
                    Keys.onUpPressed: panel.stepProject(-1)
                    Keys.onDownPressed: panel.stepProject(1)
                    Keys.onReturnPressed: panel.projectsOpen = !panel.projectsOpen
                    Keys.onEnterPressed: panel.projectsOpen = !panel.projectsOpen
                    Keys.onSpacePressed: panel.projectsOpen = !panel.projectsOpen
                    Keys.onEscapePressed: panel.handleEscape()
                    onActiveFocusChanged: if (!activeFocus) panel.projectsOpen = false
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
                            font.family: Appearance.uiFont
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
                        onClicked: {
                            panel.remindersOpen = false;
                            panel.projectsOpen = !panel.projectsOpen;
                        }
                    }
                }
                Rectangle {
                    id: reminderChip
                    Layout.preferredHeight: 22
                    Layout.maximumWidth: 200
                    Layout.preferredWidth: reminderRow.implicitWidth + 16
                    radius: DesktopStyle.i3 ? 0 : 11
                    clip: true
                    color: reminderMouse.containsMouse || panel.remindersOpen ? Appearance.hover : Appearance.control
                    // Keyboard: focusing it opens the picker; Up/Down move,
                    // Space/Enter check the highlighted row, Tab moves on.
                    border.width: activeFocus ? 2 : 0
                    border.color: Theme.text
                    KeyNavigation.tab: panel.ordered.length ? listKeys : titleField.input
                    KeyNavigation.backtab: projectChip
                    Keys.onUpPressed: reminderPicker.move(-1)
                    Keys.onDownPressed: reminderPicker.move(1)
                    Keys.onSpacePressed: reminderPicker.activateCurrent()
                    Keys.onReturnPressed: reminderPicker.activateCurrent()
                    Keys.onEnterPressed: reminderPicker.activateCurrent()
                    Keys.onEscapePressed: panel.handleEscape()
                    onActiveFocusChanged: {
                        if (activeFocus) {
                            panel.openReminders();
                            reminderPicker.currentIndex = 0;
                        } else {
                            // Keep it open when the focus went into its custom field.
                            Qt.callLater(() => { if (!reminderPicker.editingCustom && !reminderChip.activeFocus) panel.remindersOpen = false; });
                        }
                    }
                    Row {
                        id: reminderRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: reminderPicker.sticky ? "notifications_active" : panel.quickReminders.length ? "notifications" : "notifications_off"
                            color: panel.quickReminders.length ? Theme.accent : Theme.muted
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 14
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 160)
                            elide: Text.ElideRight
                            text: panel.remindersTouched ? reminderPicker.summary
                                : panel.quickAllDay ? Language.tr("Sin recordatorio", "No reminder") : Language.tr("A tiempo", "On time")
                            color: Theme.text
                            font.family: Appearance.uiFont
                            font.pixelSize: 11
                        }
                    }
                    MouseArea {
                        id: reminderMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: panel.remindersOpen ? panel.remindersOpen = false : panel.openReminders()
                    }
                }
                Item { Layout.fillWidth: true }
                }
                ReminderPicker {
                    id: reminderPicker
                    Layout.fillWidth: true
                    visible: panel.remindersOpen && !panel.showToken
                    allDay: panel.quickAllDay
                    keyboardActive: reminderChip.activeFocus
                    onDone: {
                        panel.remindersOpen = false;
                        titleField.forceActiveFocus();
                    }
                }

                // Errors.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: errorText.implicitHeight + 14
                    visible: !panel.showToken && !!(panel.store.error || panel.store.partialError)
                    radius: Appearance.controlRadius
                    color: Theme.alpha(Theme.red, .14)
                    Text {
                        id: errorText
                        anchors.fill: parent
                        anchors.margins: 7
                        text: panel.store.error || panel.store.partialError
                        color: Theme.text
                        wrapMode: Text.Wrap
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                }

                // Task list.
                Flickable {
                    id: list
                    visible: !panel.showToken
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: Math.min(rows.implicitHeight, 460)
                    Layout.minimumHeight: Math.min(rows.implicitHeight, 60)
                    contentHeight: rows.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    // Invisible focus target for the task list (Tab reaches it).
                    Item {
                        id: listKeys
                        KeyNavigation.tab: titleField.input
                        KeyNavigation.backtab: reminderChip
                        Keys.onPressed: event => panel.listKey(event)
                        onActiveFocusChanged: if (!activeFocus) panel.armedDeleteId = ""
                    }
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
                                : !panel.store.connected ? Language.tr("Conecta TickTick con tu token de API para ver tus tareas", "Connect TickTick with your API token to see your tasks")
                                : Language.tr("Nada pendiente para hoy", "Nothing due today")
                            color: Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 13
                        }
                    }
                }

                // Footer.
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 11
                    text: panel.listFocused ? Language.tr("↑↓ moverse · Enter editar · Espacio completar · Supr borrar", "↑↓ move · Enter edit · Space complete · Del delete")
                        : reminderChip.activeFocus ? Language.tr("↑↓ elegir · Espacio marcar · Tab seguir", "↑↓ choose · Space toggle · Tab next")
                        : projectChip.activeFocus ? Language.tr("↑↓ cambiar de lista · Enter ver todas", "↑↓ change list · Enter show all")
                        : (panel.store.next ? Language.tr("Siguiente: ", "Next: ") + panel.store.next.time + " · " + panel.store.next.title + "   " : "")
                        + (panel.store.saving ? Language.tr("Guardando…", "Saving…")
                        : panel.store.fetchedAt ? Language.tr("Actualizado ", "Updated ") + Qt.formatTime(new Date(panel.store.fetchedAt), "HH:mm") : "")
                }
            }

            // Project dropdown, above the list. The dialog grows to contain it, so
            // the compositor blurs what is behind the panel; the panel's own
            // content under the menu is blurred here, since a surface cannot
            // blur itself.
            GlassSurface {
                id: projectMenu
                visible: panel.projectsOpen
                // mapToItem() is not reactive; place the menu whenever it opens
                // or the layout above it moves.
                property point anchorPoint: Qt.point(0, 0)
                function place() {
                    const p = projectChip.mapToItem(dialog, 0, projectChip.height + 4);
                    anchorPoint = Qt.point(p.x, p.y);
                }
                x: anchorPoint.x
                y: anchorPoint.y
                onVisibleChanged: if (visible) { place(); Qt.callLater(place); }
                Connections {
                    target: content
                    function onImplicitHeightChanged() { if (projectMenu.visible) Qt.callLater(projectMenu.place); }
                }
                z: 10
                width: 240
                height: Math.min(projectList.contentHeight + 12, 260)
                radius: DesktopStyle.i3 ? 0 : 12
                ShaderEffectSource {
                    id: underMenu
                    anchors.fill: parent
                    sourceItem: content
                    sourceRect: Qt.rect(projectMenu.x - content.x, projectMenu.y - content.y, projectMenu.width, projectMenu.height)
                    live: projectMenu.visible
                    visible: false
                }
                Rectangle {
                    id: menuShape
                    anchors.fill: parent
                    radius: projectMenu.radius
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    z: -1
                    anchors.fill: parent
                    source: underMenu
                    blurEnabled: true
                    blur: 1
                    blurMax: 48
                    maskEnabled: true
                    maskSource: menuShape
                }
                Rectangle {
                    z: -1
                    anchors.fill: parent
                    radius: projectMenu.radius
                    color: Appearance.panel
                }
                ListView {
                    id: projectList
                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    model: panel.projectChoices
                    delegate: Rectangle {
                        id: option
                        required property var modelData
                        width: ListView.view.width
                        height: 28
                        radius: DesktopStyle.i3 ? 0 : 8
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
                            font.family: Appearance.uiFont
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
            id: taskRow
            required property var modelData
            Layout.fillWidth: true
            task: modelData
            store: panel.store
            editing: panel.editingId === modelData.id
            keyboardCurrent: panel.listFocused && panel.ordered[panel.focusIndex]?.id === modelData.id
            deleteArmed: panel.armedDeleteId === modelData.id
            onKeyboardCurrentChanged: if (keyboardCurrent) Qt.callLater(() => panel.ensureVisible(taskRow))
            onEditRequested: id => {
                panel.focusIndex = Math.max(0, panel.ordered.findIndex(t => t.id === id));
                panel.editingId = id;
            }
            onCloseRequested: {
                panel.editingId = "";
                Qt.callLater(panel.focusList);  // back to the list, on the same task
            }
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
        font.family: Appearance.uiFont
        font.pixelSize: 10
        font.weight: Font.DemiBold
        font.letterSpacing: 0.8
    }

    BusyCursor { busy: panel.store.busy || panel.store.connecting }
}
