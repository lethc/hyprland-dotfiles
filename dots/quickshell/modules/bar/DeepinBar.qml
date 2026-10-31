pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../widgets"
import "../../core/BarPreview.js" as Preview

Item {
    id: deepin
    required property var barWindow
    required property var desktop
    required property var menus
    required property var desktopMenus
    property bool applicationMenuOpen: false
    property real rightWidth: 0
    signal launcherRequested
    signal searchRequested
    signal windowsRequested
    signal desktopActionRequested(string action, var item)
    signal taskMenuRequested(var target, real positionX)
    readonly property var leftKeys: ["left:deepin-launcher", "left:deepin-search", "left:deepin-workspaces", "left:deepin-menu"]
    readonly property var orderedKeys: BarLayout.arrange(leftKeys, "left", barWindow.screen.name)
    readonly property var buttons: [
        {
            key: leftKeys[0],
            name: Language.tr("Aplicaciones", "Applications"),
            icon: "apps"
        },
        {
            key: leftKeys[1],
            name: Language.tr("Buscar", "Search"),
            icon: "search"
        },
        {
            key: leftKeys[2],
            name: Language.tr("Vista multitarea", "Multitasking view"),
            icon: "view_agenda"
        },
        {
            key: leftKeys[3],
            name: Language.tr("Menú de aplicación", "Application menu"),
            icon: "menu"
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
            deepin.applicationMenuOpen=false;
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
        columns: 4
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
                            deepin.launcherRequested();
                        else if (slot.reorderKey === deepin.leftKeys[1])
                            deepin.searchRequested();
                        else if (slot.reorderKey === deepin.leftKeys[2])
                            deepin.windowsRequested();
                        else if (deepinMenu.items.length)
                            deepin.applicationMenuOpen = !deepin.applicationMenuOpen;
                    }
                }
            }
        }
    }
    BottomTasks {
        id: apps
        visible: !deepin.applicationMenuOpen
        x: Math.max(left.width + 24, Math.min((parent.width - width) / 2, parent.width - deepin.rightWidth - width - 20))
        anchors.verticalCenter: parent.verticalCenter
        availableWidth: Math.max(0, parent.width - left.width - deepin.rightWidth - 60)
        width: implicitWidth
        barWindow: deepin.barWindow
        desktop: deepin.desktop
        onTaskMenuRequested: (target, x) => deepin.taskMenuRequested(target, apps.x + x)
    }
    GlobalMenuBar {
        id: deepinMenu
        visible: deepin.applicationMenuOpen
        x: left.width + 20
        anchors.verticalCenter: parent.verticalCenter
        availableWidth: Math.max(0, parent.width - x - deepin.rightWidth - 20)
        barWindow: deepin.barWindow
        menus: deepin.menus
        desktopMenus: deepin.desktopMenus
        onItemsChanged: if (!items.length)
            deepin.applicationMenuOpen = false
        onMenuOpenChanged: if (!menuOpen)
            deepin.applicationMenuOpen = false
        onDesktopActionRequested: (action, item) => deepin.desktopActionRequested(action, item)
    }
}
