pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "WorkspaceOverview.js" as Overview

// Keybind-opened overlays require an exclusive layer, never a grabbing popup.
PanelWindow {
    id: switcher
    required property var barWindow
    required property var resolveIcon
    property bool overview: true
    property string workspaceFilter: ""
    property string selectedAddress: ""
    property string destinationName: "1"
    property string error: ""
    property string message: ""
    property var pending: null
    property bool dragActive: false
    property var dragPayload: null
    property string dragIcon: ""
    readonly property var dragItem: dragPreview
    readonly property bool busy: worker.running
    readonly property string query: search.text.trim()
    readonly property bool showingOverview: overview && query.length === 0
    readonly property var allWindows: Hyprland.toplevels.values.filter(window => window?.workspace?.name && window.workspace.name !== DockConfig.minimizedWorkspace && window.lastIpcObject?.mapped !== false)
    readonly property var workspaceList: Overview.workspaces(Hyprland.workspaces.values.map(workspace => ({
                name: workspace.name,
                monitor: workspace.monitor?.name || ""
            })), allWindows.map(window => ({
                workspace: workspaceName(window)
            })), text => Language.t(text))
    readonly property var matches: allWindows.filter(window => (!workspaceFilter || workspaceName(window) === workspaceFilter) && Overview.matches(query, [window?.title, appName(window), workspaceLabel(workspaceName(window)), workspaceName(window)]))
    readonly property var selectedWindow: matches.find(window => windowAddress(window) === selectedAddress) || matches[0] || null
    readonly property int selectedIndex: matches.indexOf(selectedWindow)
    readonly property var visibleWorkspaces: workspaceList.filter(record => !query || matches.some(window => workspaceName(window) === record.name) || Overview.matches(query, [record.name, record.label]))
    readonly property var workspaceGroupsModel: Overview.groups(visibleWorkspaces, Quickshell.screens.map(screen => screen.name), text => Language.t(text))
    readonly property int columns: Math.max(2, Math.min(5, Math.floor((dialog.width - 30) / 240)))

    function windowAddress(window) {
        if (!window || typeof window.address !== "string")
            return "";
        const address = window.address.startsWith("0x") ? window.address : "0x" + window.address;
        return /^0x[0-9a-fA-F]+$/.test(address) ? address : "";
    }
    function workspaceName(window) {
        return window?.workspace?.name || "";
    }
    function workspaceLabel(name) {
        return Overview.label(name, text => Language.t(text));
    }
    function entry(window) {
        return window ? DesktopEntries.heuristicLookup(window.wayland?.appId || window.lastIpcObject?.class || "") : null;
    }
    function appName(window) {
        return entry(window)?.name || window?.wayland?.appId || window?.lastIpcObject?.class || Language.t("Aplicación");
    }
    function icon(window) {
        const name = entry(window)?.icon || window?.wayland?.appId || window?.lastIpcObject?.class || "application-x-executable";
        return name.startsWith("/") ? "file://" + name : resolveIcon(name);
    }
    function payload(window) {
        if (!window || !allWindows.includes(window) || !windowAddress(window))
            return null;
        const pid = Number(window.lastIpcObject?.pid);
        if (!Number.isInteger(pid) || pid <= 0)
            return null;
        return {
            address: windowAddress(window),
            expectedPid: pid,
            expectedWorkspace: workspaceName(window)
        };
    }
    function selectWindow(window) {
        selectedAddress = windowAddress(window);
    }
    function selectStep(direction) {
        if (!matches.length)
            return;
        const index = (selectedIndex + direction + matches.length) % matches.length;
        selectWindow(matches[index]);
        if (!showingOverview) {
            list.positionViewAtIndex(index, ListView.Contain);
        } else {
            const name = workspaceName(matches[index]);
            for (let i = 0; i < workspaceGroupsModel.length; ++i) {
                const workspaceIndex = workspaceGroupsModel[i].workspaces.findIndex(record => record.name === name);
                const section = workspaceSections.itemAt(i);
                if (workspaceIndex < 0 || !section)
                    continue;
                const top = section.y + 26 + Math.floor(workspaceIndex / columns) * 166;
                if (top < workspaceView.contentY)
                    workspaceView.contentY = top;
                else if (top + 156 > workspaceView.contentY + workspaceView.height)
                    workspaceView.contentY = top + 156 - workspaceView.height;
                break;
            }
        }
    }
    function run(request) {
        if (busy || !request)
            return;
        error = "";
        message = "";
        pending = request;
        worker.running = true;
    }
    function activate(window) {
        const value = payload(window);
        if (value)
            run(Object.assign({}, value, {
                action: "activate"
            }));
    }
    function movePayload(value, destination) {
        if (!value || !destination || destination === DockConfig.minimizedWorkspace || value.expectedWorkspace === destination || value.workspace === destination)
            return;
        destinationName = destination;
        run(Object.assign({}, value, {
            action: "move",
            workspace: destination
        }));
    }
    function moveSelected() {
        movePayload(payload(selectedWindow), destinationName);
    }
    function prepareDrag(window, point) {
        dragPayload = payload(window);
        dragIcon = icon(window);
        dragPreview.x = point.x - dragPreview.width / 2;
        dragPreview.y = point.y - dragPreview.height / 2;
    }
    function finishDrag() {
        dragPreview.Drag.drop();
        cancelDrag();
    }
    function cancelDrag() {
        dragPreview.Drag.cancel();
        dragActive = false;
        dragPayload = null;
    }
    function showWorkspaceList(name) {
        workspaceFilter = name;
        overview = false;
        selectedAddress = "";
        search.forceActiveFocus();
    }
    function activateWorkspace(name) {
        if (!name || name === DockConfig.minimizedWorkspace || /[\u0000-\u001f]/.test(name))
            return;
        const special = barWindow.monitor?.lastIpcObject?.specialWorkspace?.name || "";
        let command = "";
        if (special && special !== name)
            command += "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(special.slice(8)) + ")); ";
        if (name.startsWith("special:")) {
            if (special !== name)
                command += "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(name.slice(8)) + "))";
        } else {
            const target = /^[1-9][0-9]*$/.test(name) ? String(Number(name)) : JSON.stringify("name:" + name);
            command += "hl.dispatch(hl.dsp.focus({workspace=" + target + "}))";
        }
        visible = false;
        if (command)
            Language.execDetached(["hyprctl", "eval", command]);
    }

    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-switcher"
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    screen: barWindow.screen
    visible: false
    anchors {
        bottom: true
        left: true
        right: true
        top: true
    }
    onVisibleChanged: {
        cancelDrag();
        if (visible) {
            error = "";
            message = "";
            workspaceFilter = "";
            search.text = "";
            selectedAddress = windowAddress(Hyprland.activeToplevel);
            destinationName = barWindow.taskWorkspaceName || "1";
            Hyprland.refreshToplevels();
            Hyprland.refreshMonitors();
            search.forceActiveFocus();
        }
    }
    Process {
        id: worker
        command: ["python3", Paths.script("dock-window.py")]
        stdinEnabled: true
        onStarted: write(JSON.stringify(switcher.pending) + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        switcher.error = result.error || Language.t("No se pudo completar la acción.");
                    } else if (result.action === "activate") {
                        switcher.visible = false;
                    } else {
                        switcher.message = Language.t("Ventana movida a ") + switcher.workspaceLabel(result.workspace);
                    }
                    Hyprland.refreshToplevels();
                    Hyprland.refreshMonitors();
                } catch (e) {
                    switcher.error = "No se pudo leer la respuesta del control de ventanas.";
                }
            }
        }
        onExited: (code, status) => {
            if ((code !== 0 || status !== 0) && !switcher.error)
                switcher.error = "El control de ventanas no pudo ejecutarse.";
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: switcher.visible = false
    }
    GlassSurface {
        id: dialog
        anchors.centerIn: parent
        width: Math.min(switcher.showingOverview ? 1320 : 1040, switcher.screen.width - 40)
        height: Math.min(switcher.screen.height - 64, switcher.showingOverview ? Math.max(420, 224 + workspaceGroups.implicitHeight) : 224 + Math.max(1, Math.min(switcher.matches.length, 7)) * 54)
        radius: 14
        Keys.onEscapePressed: switcher.visible = false
        MouseArea {
            anchors.fill: parent
        }
        Text {
            x: 20
            y: 18
            text: Language.t("Ventanas y espacios")
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 18
            font.bold: true
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 20
            y: 14
            spacing: 6
            DesktopButton {
                text: Language.t("Espacios")
                primary: switcher.showingOverview
                onClicked: {
                    switcher.workspaceFilter = "";
                    search.text = "";
                    switcher.overview = true;
                }
            }
            DesktopButton {
                text: Language.t("Lista")
                primary: !switcher.showingOverview
                onClicked: {
                    switcher.workspaceFilter = "";
                    switcher.overview = false;
                }
            }
            DesktopButton {
                text: "×"
                width: 28
                onClicked: switcher.visible = false
            }
        }
        Rectangle {
            x: 20
            y: 54
            width: parent.width - 40
            height: 34
            radius: 7
            color: Appearance.control
            border.width: 1
            border.color: search.activeFocus ? Theme.alpha(Theme.accent, 0.7) : Appearance.hairline
            Text {
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                text: Language.t("Buscar aplicaciones, ventanas o espacios…")
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 13
                visible: !search.text.length
            }
            TextInput {
                id: search
                x: 11
                y: 0
                width: parent.width - 85
                height: parent.height
                color: Theme.text
                font.family: "Google Sans Flex"
                font.pixelSize: 13
                verticalAlignment: TextInput.AlignVCenter
                selectByMouse: true
                clip: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        switcher.visible = false;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        switcher.activate(switcher.selectedWindow);
                        event.accepted = true;
                    } else if ([Qt.Key_Down, Qt.Key_Up, Qt.Key_Tab, Qt.Key_Backtab].includes(event.key)) {
                        switcher.selectStep(event.key === Qt.Key_Up || event.key === Qt.Key_Backtab ? -1 : 1);
                        event.accepted = true;
                    }
                }
                onTextChanged: {
                    switcher.cancelDrag();
                    switcher.selectedAddress = "";
                    list.contentY = 0;
                }
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 11
                anchors.verticalCenter: parent.verticalCenter
                text: switcher.matches.length + Language.t(" ventanas")
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 11
            }
        }
        Text {
            x: 20
            y: 97
            text: switcher.workspaceFilter ? switcher.workspaceLabel(switcher.workspaceFilter) : switcher.query ? Language.t("Resultados en todos los espacios") : Language.t("Todos los espacios · ") + switcher.workspaceList.length + Language.t(" destinos")
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 11
        }
        Flickable {
            id: workspaceView
            x: 20
            y: 118
            width: parent.width - 40
            height: parent.height - 216
            visible: switcher.showingOverview
            clip: true
            contentWidth: width
            contentHeight: workspaceGroups.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }
            Column {
                id: workspaceGroups
                width: parent.width
                spacing: 18
                Repeater {
                    id: workspaceSections
                    model: switcher.workspaceGroupsModel
                    Item {
                        id: section
                        required property var modelData
                        width: workspaceGroups.width
                        height: 26 + workspaceGrid.implicitHeight
                        Text {
                            width: parent.width
                            height: 18
                            text: section.modelData.label
                            textFormat: Text.PlainText
                            color: Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Grid {
                            id: workspaceGrid
                            y: 26
                            width: parent.width
                            columns: switcher.columns
                            spacing: 10
                            Repeater {
                                model: section.modelData.workspaces
                                WorkspaceCard {
                                    required property var modelData
                                    controller: switcher
                                    record: modelData
                                    width: (workspaceGrid.width - (workspaceGrid.columns - 1) * workspaceGrid.spacing) / workspaceGrid.columns
                                    height: 156
                                }
                            }
                        }
                    }
                }
            }
        }
        ListView {
            id: list
            x: 20
            y: 118
            width: parent.width - 40
            height: parent.height - 216
            visible: !switcher.showingOverview
            clip: true
            model: switcher.matches
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }
            delegate: OverviewWindowTile {
                required property var modelData
                controller: switcher
                windowData: modelData
                listMode: true
                width: ListView.view.width
                height: 50
            }
        }
        Text {
            x: 20
            y: 144
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            visible: switcher.showingOverview ? switcher.visibleWorkspaces.length === 0 : switcher.matches.length === 0
            text: switcher.query ? Language.t("No se encontraron ventanas o espacios") : Language.t("No hay ventanas abiertas")
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 13
        }
        Rectangle {
            x: 20
            y: parent.height - 88
            width: parent.width - 40
            height: 1
            color: Appearance.divider
        }
        Text {
            x: 20
            y: parent.height - 69
            width: Math.max(80, parent.width - 520)
            text: switcher.selectedWindow ? switcher.appName(switcher.selectedWindow) + " · " + switcher.workspaceLabel(switcher.workspaceName(switcher.selectedWindow)) : Language.t("Selecciona una ventana")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 12
        }
        ComboBox {
            id: destination
            anchors.right: moveButton.left
            anchors.rightMargin: 8
            y: parent.height - 75
            width: 235
            height: 28
            model: switcher.workspaceList.map(record => record.label)
            currentIndex: Math.max(0, switcher.workspaceList.findIndex(record => record.name === switcher.destinationName))
            enabled: !switcher.busy
            Accessible.name: Language.t("Espacio de destino")
            onActivated: index => switcher.destinationName = switcher.workspaceList[index].name
            background: Rectangle {
                color: Appearance.control
                border.width: 1
                border.color: Appearance.hairline
                radius: 5
            }
            contentItem: Text {
                text: destination.displayText
                leftPadding: 9
                rightPadding: 20
                verticalAlignment: Text.AlignVCenter
                color: Theme.text
                elide: Text.ElideRight
                font.family: "Google Sans Flex"
                font.pixelSize: 12
            }
            indicator: Text {
                x: destination.width - 18
                anchors.verticalCenter: parent.verticalCenter
                text: "⌄"
                color: Theme.muted
                font.pixelSize: 14
            }
            popup: Popup {
                y: -height - 4
                width: destination.width
                implicitHeight: Math.min(300, destinationList.contentHeight + 12)
                padding: 6
                background: GlassSurface {
                    radius: 7
                }
                contentItem: ListView {
                    id: destinationList
                    clip: true
                    implicitHeight: contentHeight
                    model: destination.popup.visible ? destination.delegateModel : null
                    currentIndex: destination.highlightedIndex
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }
                }
            }
            delegate: ItemDelegate {
                id: option
                required property int index
                required property string modelData
                width: destination.width - 12
                height: 28
                highlighted: destination.highlightedIndex === index
                background: Rectangle {
                    color: option.highlighted ? Appearance.selection : "transparent"
                    radius: 4
                }
                contentItem: Text {
                    text: option.modelData
                    color: Theme.text
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                }
            }
        }
        DesktopButton {
            id: moveButton
            anchors.right: parent.right
            anchors.rightMargin: 20
            y: parent.height - 75
            height: 28
            width: 90
            primary: true
            text: switcher.busy ? Language.t("Moviendo…") : Language.t("Mover")
            enabled: !switcher.busy && switcher.selectedWindow !== null && switcher.workspaceName(switcher.selectedWindow) !== switcher.destinationName
            onClicked: switcher.moveSelected()
        }
        Text {
            x: 20
            y: parent.height - 33
            width: parent.width - 40
            text: switcher.error || switcher.message || (switcher.showingOverview ? Language.t("Arrastra a otro espacio · Clic para seleccionar · Doble clic / Enter para activar · Esc para cerrar") : Language.t("Clic para activar · Clic derecho para seleccionar y mover · ↑ ↓ para recorrer · Esc para cerrar"))
            textFormat: Text.PlainText
            color: switcher.error ? Theme.red : Theme.muted
            elide: Text.ElideRight
            font.family: "Google Sans Flex"
            font.pixelSize: 11
        }
    }
    Rectangle {
        id: dragPreview
        property var payload: switcher.dragPayload
        width: 62
        height: 54
        radius: 8
        color: Appearance.panel
        border.width: 1
        border.color: Theme.accent
        z: 100
        visible: switcher.dragActive
        Drag.active: switcher.dragActive
        Drag.source: dragPreview
        Drag.keys: ["workspace-window"]
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.supportedActions: Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        AppIcon {
            anchors.centerIn: parent
            width: 36
            height: 36
            iconSource: switcher.dragIcon
        }
    }
}
