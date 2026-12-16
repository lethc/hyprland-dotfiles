pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../widgets"

Rectangle {
    id: tasks

    property real availableWidth: 0
    required property var barWindow
    required property var desktop

    readonly property bool hasApps: apps.count > 0 && availableWidth >= Appearance.barControlHeight

    signal activationRequested
    signal contextMenuRequested(var target, real positionX)

    function appName(window) {
        return DesktopEntries.heuristicLookup(window.appId)?.name || window.appId || Language.t("Aplicación");
    }
    function itemWidth(window) {
        // Reserve the bold width even when inactive, so focus never shifts labels.
        return Math.min(180, Math.ceil(nameMetrics.advanceWidth(appName(window))) + 20);
    }

    FontMetrics {
        id: nameMetrics
        font.family: Appearance.uiFont
        font.pixelSize: 12
        font.bold: true
    }

    color: "transparent"
    height: Appearance.barControlHeight
    visible: apps.count > 0 && width >= Appearance.barControlHeight
    implicitWidth: Math.max(0, Math.min(360, apps.implicitWidth, tasks.availableWidth))
    width: implicitWidth

    ListView {
        id: apps

        anchors.fill: parent
        clip: true
        implicitWidth: model.reduce((total, window) => total + tasks.itemWidth(window), 0) + Math.max(0, count - 1) * spacing
        currentIndex: model.findIndex(window => window.activated)
        boundsBehavior: Flickable.StopAtBounds

        function revealActive() {
            if (currentIndex >= 0)
                positionViewAtIndex(currentIndex, ListView.Contain);
        }
        onCurrentIndexChanged: Qt.callLater(revealActive)
        onCountChanged: Qt.callLater(revealActive)
        onWidthChanged: Qt.callLater(revealActive)
        model: Hyprland.toplevels.values.filter(window => window.workspace?.name !== DockConfig.minimizedWorkspace && tasks.barWindow.taskWorkspaceName !== "" && window.workspace?.name === tasks.barWindow.taskWorkspaceName && window.wayland).map(window => window.wayland)
        orientation: ListView.Horizontal
        spacing: 4

        delegate: Rectangle {
            id: app

            readonly property string name: tasks.appName(modelData)
            required property var modelData

            color: appMouse.pressed ? Appearance.pressed : appMouse.containsMouse ? Appearance.hover : "transparent"
            height: Appearance.barControlHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : height / 2)
            width: tasks.itemWidth(modelData)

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
            Text {
                renderType: Text.CurveRendering
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                color: app.modelData.activated ? Theme.text : Theme.alpha(Theme.text, 0.78)
                font.family: Appearance.uiFont
                font.pixelSize: 12
                font.bold: app.modelData.activated
                text: app.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            BarTooltip {
                target: app
                text: app.name + (app.modelData.title && app.modelData.title !== app.name ? " · " + app.modelData.title : "")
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
                        app.modelData.activate();
                    }
                }
            }
        }
    }
}
