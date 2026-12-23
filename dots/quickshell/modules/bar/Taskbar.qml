pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../core/TaskbarFit.js" as Fit
import "../../widgets"

Rectangle {
    id: tasks

    property real availableWidth: 0
    required property var barWindow
    required property var desktop

    // Read this list, never `apps.model`: Qt gives that back as raw pointers, and reading one
    // of a window that has just closed crashes Quickshell. Here a closed window is null.
    readonly property var windows: Hyprland.toplevels.values.filter(window => window.workspace?.name !== DockConfig.minimizedWorkspace && tasks.barWindow.taskWorkspaceName !== "" && window.workspace?.name === tasks.barWindow.taskWorkspaceName && window.wayland).map(window => window.wayland)
    // One capsule with a segment per application. Icons with names, icons with only the
    // active name, or icons alone: whichever fits (TaskbarFit.js).
    // The named one stays named while the focus is on the other screen.
    property var lastActive: null
    readonly property int activeIndex: windows.findIndex(window => window?.activated)
    readonly property int namedIndex: activeIndex >= 0 ? activeIndex : windows.indexOf(lastActive)
    readonly property var activeWindow: windows[activeIndex] ?? null
    function followActive() {
        if (activeWindow)
            lastActive = activeWindow;
        Qt.callLater(apps.revealActive);
    }
    onActiveWindowChanged: followActive()
    Component.onCompleted: followActive()
    readonly property var fit: Fit.fit(windows.map(window => itemWidth(window)), namedIndex, availableWidth)

    readonly property bool hasApps: apps.count > 0 && availableWidth >= Appearance.barControlHeight

    signal activationRequested
    signal contextMenuRequested(var target, real positionX)

    function appName(window) {
        return DesktopEntries.heuristicLookup(window?.appId ?? "")?.name || window?.appId || Language.t("Aplicación");
    }
    function appIcon(window) {
        const entry = DesktopEntries.heuristicLookup(window?.appId ?? "");
        return desktop.appIcon(entry?.icon || window?.appId || "application-x-executable");
    }
    function itemWidth(window) {
        // Reserve the bold width even when inactive, so focus never shifts labels.
        return Math.min(195, Math.ceil(nameMetrics.advanceWidth(appName(window))) + Fit.nameExtra);
    }

    FontMetrics {
        id: nameMetrics
        font.family: Appearance.uiFont
        font.pixelSize: 12
        font.bold: true
    }

    color: Theme.alpha(Theme.text, 0.09)
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : height / 2)
    height: Appearance.barControlHeight
    visible: apps.count > 0 && width >= Appearance.barControlHeight
    implicitWidth: Math.max(0, Math.min(tasks.fit.width, tasks.availableWidth))
    width: implicitWidth

    ListView {
        id: apps

        anchors.fill: parent
        anchors.margins: Fit.inset(count)
        clip: true
        // The view resets its own index with each new list; the active one is tasks.activeIndex.
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds

        function revealActive() {
            if (tasks.activeIndex >= 0)
                positionViewAtIndex(tasks.activeIndex, ListView.Contain);
        }
        onCountChanged: Qt.callLater(revealActive)
        onWidthChanged: Qt.callLater(revealActive)
        model: tasks.windows
        orientation: ListView.Horizontal
        spacing: Fit.gap

        delegate: Rectangle {
            id: app

            readonly property string name: tasks.appName(modelData)
            required property var modelData
            required property int index
            readonly property bool named: tasks.fit.mode === "names" || (tasks.fit.mode === "active" && index === tasks.namedIndex)

            color: appMouse.pressed ? Appearance.pressed : modelData?.activated ? Appearance.selection : appMouse.containsMouse ? Appearance.hover : "transparent"
            height: apps.height
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : height / 2)
            width: tasks.fit.widths[index] ?? Fit.iconWidth

            SurfaceEdge {
                anchors.fill: parent
                radius: app.radius
                strength: .5
                visible: !DesktopStyle.kali && appMouse.containsMouse
            }
            Behavior on color {
                ColorAnimation {
                    duration: 140
                }
            }
            AppIcon {
                id: appIcon
                x: app.named ? 7 : (app.width - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                sourceSize: Qt.size(28, 28)
                iconSource: tasks.appIcon(app.modelData)
            }
            Text {
                visible: app.named
                renderType: Text.CurveRendering
                anchors.fill: parent
                anchors.leftMargin: 26
                anchors.rightMargin: 5
                color: app.modelData?.activated ? Theme.text : Theme.alpha(Theme.text, 0.78)
                font.family: Appearance.uiFont
                font.pixelSize: 12
                font.bold: app.modelData?.activated
                text: app.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            BarTooltip {
                target: app
                text: app.name + (app.modelData?.title && app.modelData.title !== app.name ? " · " + app.modelData.title : "")
                hovered: appMouse.containsMouse && !appMouse.pressed
            }
            MouseArea {
                id: appMouse

                acceptedButtons: Qt.LeftButton | Qt.RightButton
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onClicked: event => {
                    if (event.button === Qt.RightButton) {
                        tasks.contextMenuRequested(app.modelData, mapToItem(tasks.barWindow.contentItem, 0, 0).x);
                    } else {
                        tasks.activationRequested();
                        app.modelData?.activate();
                    }
                }
            }
        }
    }
}
