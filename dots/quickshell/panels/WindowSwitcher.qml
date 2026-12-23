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
            })), text => Language.t(text), workspaceHomes)
    readonly property var matches: allWindows.filter(window => (!workspaceFilter || workspaceName(window) === workspaceFilter) && Overview.matches(query, [window?.title, appName(window), workspaceLabel(workspaceName(window)), workspaceName(window)]))
    readonly property var selectedWindow: matches.find(window => windowAddress(window) === selectedAddress) || matches[0] || null
    readonly property int selectedIndex: matches.indexOf(selectedWindow)
    readonly property var visibleWorkspaces: workspaceList.filter(record => !query || matches.some(window => workspaceName(window) === record.name) || Overview.matches(query, [record.name, record.label]))
    readonly property var workspaceGroupsModel: Overview.groups(visibleWorkspaces, Array.from(Quickshell.screens).sort((a, b) => a.x - b.x || a.y - b.y).map(screen => screen.name), text => Language.t(text), workspaceHomes)
    // From Hyprland's rules, read each time it opens.
    property var workspaceHomes: ({})
    readonly property int cardHeight: 132
    readonly property int emptyCardHeight: 48
    readonly property int cardGap: 14
    readonly property int sectionHeading: 28
    readonly property int contentTop: 108
    readonly property int footerSpace: 86
    readonly property int columns: Math.max(2, Math.min(5, Math.floor((dialog.width - 48 + cardGap) / (236 + cardGap))))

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
        const stableId = parseInt(window.lastIpcObject?.stableId, 16);
        return {
            address: windowAddress(window),
            expectedPid: pid,
            expectedStableId: Number.isSafeInteger(stableId) && stableId > 0 ? stableId : undefined,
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
                const top = section.y + sectionHeading + Math.floor(workspaceIndex / columns) * (cardHeight + cardGap);
                if (top < workspaceView.contentY)
                    workspaceView.contentY = top;
                else if (top + cardHeight > workspaceView.contentY + workspaceView.height)
                    workspaceView.contentY = top + cardHeight - workspaceView.height;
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
    function swapPayload(source, target) {
        if (source.address === target.address || source.expectedWorkspace !== target.expectedWorkspace)
            return;
        run(Object.assign({}, source, {
            action: "swap",
            targetAddress: target.address,
            targetPid: target.expectedPid,
            targetStableId: target.expectedStableId
        }));
    }
    function moveSelected() {
        movePayload(payload(selectedWindow), destinationName);
    }
    function prepareDrag(window, point) {
        dragPayload = payload(window);
        dragIcon = icon(window);
        positionDrag(point);
    }
    function positionDrag(point) {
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
            rules.running = true;
            search.forceActiveFocus();
        }
    }
    Process {
        id: rules
        running: true
        command: ["hyprctl", "workspacerules", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    switcher.workspaceHomes = Overview.homes(JSON.parse(text));
                } catch (e) {}
            }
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
                    } else if (result.action === "swap") {
                        switcher.message = Language.t("Posiciones intercambiadas");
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
        height: Math.min(switcher.screen.height - 64, switcher.contentTop + switcher.footerSpace + (switcher.showingOverview ? Math.max(226, workspaceGroups.implicitHeight) : Math.max(1, Math.min(switcher.matches.length, 7)) * 61))
        radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 6 : 20
        color: DesktopStyle.i3 ? Appearance.i3Menu.background : Appearance.panel
        border.width: DesktopStyle.i3 ? 1 : 0
        border.color: DesktopStyle.i3Colors.focused.border
        edgeStrength: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? .4 : 1
        Keys.onEscapePressed: switcher.visible = false
        MouseArea {
            anchors.fill: parent
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 24
            y: 20
            spacing: 6
            ChoiceChip {
                text: Language.t("Espacios")
                chosen: switcher.showingOverview
                onClicked: {
                    switcher.workspaceFilter = "";
                    search.text = "";
                    switcher.overview = true;
                    search.forceActiveFocus();
                }
            }
            ChoiceChip {
                text: Language.t("Lista")
                chosen: !switcher.showingOverview
                onClicked: {
                    switcher.workspaceFilter = "";
                    switcher.overview = false;
                    search.forceActiveFocus();
                }
            }
            ChoiceChip {
                text: "×"
                width: 28
                onClicked: switcher.visible = false
            }
        }
        Item {
            x: 24
            y: 16
            width: parent.width - 254
            height: 38
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "search"
                color: Appearance.uiAccent
                font.family: "Material Symbols Rounded"
                font.pixelSize: 27
            }
            Text {
                x: 40
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 40
                elide: Text.ElideRight
                text: Language.t("Buscar aplicaciones, ventanas o espacios…")
                color: Appearance.uiMuted
                font.family: Appearance.uiFont
                font.pixelSize: 20
                visible: !search.text.length
            }
            TextInput {
                id: search
                x: 40
                y: 0
                width: parent.width - 40
                height: parent.height
                color: Appearance.uiText
                font.family: Appearance.uiFont
                font.pixelSize: 20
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
        }
        Rectangle {
            x: 24
            y: 68
            width: parent.width - 48
            height: 1
            color: Appearance.uiDivider
        }
        Text {
            x: 24
            y: 82
            width: parent.width - 180
            text: switcher.workspaceFilter ? switcher.workspaceLabel(switcher.workspaceFilter) : switcher.query ? Language.t("Resultados en todos los espacios") : Language.t("Ventanas y espacios")
            color: Appearance.uiMuted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            elide: Text.ElideRight
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 24
            y: 82
            text: switcher.matches.length + Language.t(" ventanas")
            color: Appearance.uiMuted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        Flickable {
            id: workspaceView
            x: 24
            y: switcher.contentTop
            width: parent.width - 48
            height: parent.height - switcher.contentTop - switcher.footerSpace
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
                spacing: 22
                Repeater {
                    id: workspaceSections
                    model: switcher.workspaceGroupsModel
                    Item {
                        id: section
                        required property var modelData
                        width: workspaceGroups.width
                        height: switcher.sectionHeading + workspaceGrid.implicitHeight
                        Text {
                            x: 2
                            width: parent.width - 4
                            height: 18
                            text: section.modelData.label
                            textFormat: Text.PlainText
                            color: Appearance.uiMuted
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Grid {
                            id: workspaceGrid
                            y: switcher.sectionHeading
                            width: parent.width
                            columns: section.modelData.empty ? switcher.columns * 2 : switcher.columns
                            spacing: switcher.cardGap
                            Repeater {
                                model: section.modelData.workspaces
                                WorkspaceCard {
                                    required property var modelData
                                    controller: switcher
                                    record: modelData
                                    monitor: Quickshell.screens.find(screen => screen.name === modelData.monitor) ?? null
                                    width: (workspaceGrid.width - (workspaceGrid.columns - 1) * workspaceGrid.spacing) / workspaceGrid.columns
                                    compact: section.modelData.empty
                                    height: compact ? switcher.emptyCardHeight : switcher.cardHeight
                                }
                            }
                        }
                    }
                }
            }
        }
        ListView {
            id: list
            x: 24
            y: switcher.contentTop
            width: parent.width - 48
            height: parent.height - switcher.contentTop - switcher.footerSpace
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
                height: 58
            }
        }
        Text {
            x: 20
            y: 144
            width: parent.width - 40
            horizontalAlignment: Text.AlignHCenter
            visible: switcher.showingOverview ? switcher.visibleWorkspaces.length === 0 : switcher.matches.length === 0
            text: switcher.query ? Language.t("No se encontraron ventanas o espacios") : Language.t("No hay ventanas abiertas")
            color: Appearance.uiMuted
            font.family: Appearance.uiFont
            font.pixelSize: 13
        }
        Text {
            x: 24
            y: parent.height - 64
            width: Math.max(80, parent.width - 520)
            text: switcher.selectedWindow ? switcher.appName(switcher.selectedWindow) + " · " + switcher.workspaceLabel(switcher.workspaceName(switcher.selectedWindow)) : Language.t("Selecciona una ventana")
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Appearance.uiText
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        ComboBox {
            id: destination
            anchors.right: moveButton.left
            anchors.rightMargin: 8
            y: parent.height - 72
            width: Math.min(235, dialog.width * 0.27)
            height: 30
            model: switcher.workspaceList.map(record => record.label)
            currentIndex: Math.max(0, switcher.workspaceList.findIndex(record => record.name === switcher.destinationName))
            enabled: !switcher.busy
            Accessible.name: Language.t("Espacio de destino")
            onActivated: index => switcher.destinationName = switcher.workspaceList[index].name
            background: Rectangle {
                color: Appearance.uiControl
                border.width: 0
                radius: DesktopStyle.i3 ? 0 : 9
            }
            contentItem: Text {
                text: destination.displayText
                leftPadding: 9
                rightPadding: 20
                verticalAlignment: Text.AlignVCenter
                color: Appearance.uiText
                elide: Text.ElideRight
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            indicator: Text {
                x: destination.width - 18
                anchors.verticalCenter: parent.verticalCenter
                text: "⌄"
                color: Appearance.uiMuted
                font.pixelSize: 14
            }
            popup: Popup {
                y: -height - 4
                width: destination.width
                implicitHeight: Math.min(300, destinationList.contentHeight + 12)
                padding: 6
                background: GlassSurface {
                    radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 6 : 12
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
                height: 32
                highlighted: destination.highlightedIndex === index
                background: Rectangle {
                    color: option.highlighted ? Appearance.uiSelection : "transparent"
                    radius: DesktopStyle.i3 ? 0 : 8
                }
                contentItem: Text {
                    text: option.modelData
                    color: Appearance.uiText
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
            }
        }
        ChoiceChip {
            id: moveButton
            anchors.right: parent.right
            anchors.rightMargin: 24
            y: parent.height - 72
            height: 30
            width: 90
            chosen: true
            text: switcher.busy ? Language.t("Moviendo…") : Language.t("Mover")
            enabled: !switcher.busy && switcher.selectedWindow !== null && switcher.workspaceName(switcher.selectedWindow) !== switcher.destinationName
            onClicked: switcher.moveSelected()
        }
        Text {
            x: 24
            y: parent.height - 27
            width: parent.width - 48
            text: switcher.error || switcher.message || (switcher.showingOverview ? Language.t("Clic o Enter para activar · Mantén pulsado y arrastra para mover o intercambiar · Clic derecho para seleccionar · Esc para cerrar") : Language.t("Clic para activar · Clic derecho para seleccionar y mover · ↑ ↓ para recorrer · Esc para cerrar"))
            textFormat: Text.PlainText
            color: switcher.error ? Theme.red : Appearance.uiMuted
            elide: Text.ElideRight
            font.family: Appearance.uiFont
            font.pixelSize: 10
        }
    }
    Rectangle {
        id: dragPreview
        property var payload: switcher.dragPayload
        width: 62
        height: 54
        radius: DesktopStyle.i3 ? 0 : 8
        color: Appearance.panel
        border.width: 0
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .8
        }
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

    BusyCursor { busy: switcher.busy }
}
