pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../widgets"
import "../../core/BarPreview.js" as Preview

Item {
    id: deepin
    required property var barWindow
    required property var desktop
    property real rightWidth: 0
    signal launcherRequested
    signal searchRequested
    signal windowsRequested
    signal taskMenuRequested(var target, real positionX)
    // The launcher sits first among the centred apps, not in this group.
    readonly property var leftKeys: ["left:deepin-search", "left:deepin-workspaces"]
    readonly property string nirvanaLauncher: {
        const data = Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share";
        return "file://" + data + "/icons/Nirvana/places/scalable/deepin-launcher.svg";
    }
    readonly property var orderedKeys: BarLayout.arrange(leftKeys, "left", barWindow.screen.name)
    readonly property var buttons: [
        {
            key: leftKeys[0],
            name: Language.tr("Buscar", "Search"),
            icon: "search"
        },
        {
            key: leftKeys[1],
            name: Language.tr("Vista multitarea", "Multitasking view"),
            icon: "view_agenda"
        }
    ]
    function publish() {
        if (DesktopStyle.deepin)
            BarLayout.publishPreview(barWindow.screen.name, "left", orderedKeys.map(key => Object.assign({
                    id: ""
                }, buttons.find(e => e.key === key))));
    }
    onOrderedKeysChanged: Qt.callLater(publish)
    onButtonsChanged: Qt.callLater(publish)
    Connections {
        target: DesktopStyle
        function onStyleNameChanged() {
            Qt.callLater(deepin.publish);
        }
    }
    Component.onCompleted: Qt.callLater(publish)
    GridLayout {
        id: left
        property var barWindow: deepin.barWindow
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        columnSpacing: 4
        rowSpacing: 0
        rows: 1
        columns: deepin.leftKeys.length
        Repeater {
            model: deepin.buttons
            BarReorderItem {
                id: slot
                required property var modelData
                reorderKey: modelData.key
                column: deepin.orderedKeys.indexOf(reorderKey)
                reorderSurface: left
                onDropped: (key, x) => {
                    const candidates = left.children.filter(c => c.reorderKey && c.reorderKey !== key).sort((a, b) => a.x - b.x);
                    const before = candidates.find(c => x < c.x + c.width / 2)?.reorderKey || "";
                    Qt.callLater(() => BarLayout.move(key, before, deepin.leftKeys, "left", deepin.barWindow.screen.name));
                }
                control: BarTile {
                    icon: slot.modelData.icon
                    iconSize: 23
                    interactive: true
                    implicitWidth: 32
                    tooltipText: slot.modelData.name
                    onClicked: {
                        if (slot.reorderKey === deepin.leftKeys[0])
                            deepin.searchRequested();
                        else
                            deepin.windowsRequested();
                    }
                }
            }
        }
    }
    // The launcher opens the centred app group, like Deepin's dock.
    Row {
        id: center
        spacing: 4
        x: Math.max(left.width + 24, Math.min((parent.width - width) / 2, parent.width - deepin.rightWidth - width - 20))
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            id: launcher
            objectName: "deepin-launcher"
            width: 36
            height: apps.height
            radius: Appearance.controlRadius
            color: launcherPointer.pressed ? Appearance.pressed : launcherPointer.containsMouse ? Appearance.hover : "transparent"
            // Nirvana's launcher icon, whatever the active icon theme;
            // the previous glyph remains if Nirvana is not installed.
            Image {
                id: launcherIcon
                anchors.centerIn: parent
                width: 28
                height: 28
                sourceSize: Qt.size(56, 56)
                source: deepin.nirvanaLauncher
                smooth: true
                mipmap: true
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }
            Text {
                anchors.centerIn: parent
                visible: launcherIcon.status !== Image.Ready
                text: "apps"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 23
                color: Theme.text
            }
            MouseArea {
                id: launcherPointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: deepin.launcherRequested()
            }
            BarTooltip {
                target: launcher
                hovered: launcherPointer.containsMouse
                text: Language.tr("Aplicaciones", "Applications")
            }
            Accessible.role: Accessible.Button
            Accessible.name: Language.tr("Aplicaciones", "Applications")
        }
        BottomTasks {
            id: apps
            availableWidth: Math.max(0, deepin.width - left.width - deepin.rightWidth - launcher.width - 64)
            width: implicitWidth
            barWindow: deepin.barWindow
            desktop: deepin.desktop
            onTaskMenuRequested: (target, x) => deepin.taskMenuRequested(target, center.x + apps.x + x)
        }
    }
}
