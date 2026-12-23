pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../core/BarPreview.js" as Preview
import "../../widgets"

GridLayout {
    id: left
    required property var barWindow
    required property var desktop
    required property var menus
    required property var desktopMenus
    required property var workspaceLayouts
    property real availableWidth: 0
    readonly property var defaultKeys: Defaults.left
    readonly property var orderedKeys: BarLayout.arrange(defaultKeys, "left", barWindow.screen.name)
    readonly property var previewItems: {
        if (!BarLayout.previewRequested || DesktopStyle.deepin)
            return [];
        const workspace = barWindow.taskWorkspaceName;
        const name = workspaces.namedWorkspaceLabels[workspace] || workspaces.names[Number(workspace)] || workspace;
        const apps = Hyprland.toplevels.values.filter(w => w.workspace?.name === workspace && w.wayland)
            .map(w => DesktopEntries.heuristicLookup(w.wayland.appId)?.name || w.wayland.appId).join(" · ");
        return Preview.leftItems(Language.english, name, apps, globalMenu.items.slice(0, 3).map(item => item.label).join(" "), workspaceLayouts.selected.shortName);
    }
    function publishPreview() {
        if (!previewItems.length)
            return;
        BarLayout.publishPreview(barWindow.screen.name, "left", orderedKeys.map(key => previewItems.find(item => item.key === key)));
    }
    Connections{target:DesktopStyle;function onStyleNameChanged(){Qt.callLater(left.publishPreview);}}
    onPreviewItemsChanged: Qt.callLater(publishPreview)
    onOrderedKeysChanged: Qt.callLater(publishPreview)
    Component.onCompleted: Qt.callLater(publishPreview)
    readonly property real chromeWidth: logoSlot.implicitWidth + spacesSlot.implicitWidth + nameSlot.implicitWidth + layoutSlot.implicitWidth + separatorSlot.implicitWidth + (notesSlot.visible ? notesSlot.implicitWidth : 0) + (todosSlot.visible ? todosSlot.implicitWidth : 0) + (extraSpecialsSlot.visible ? extraSpecialsSlot.implicitWidth : 0)
    readonly property real contentBudget: Math.max(0, availableWidth - chromeWidth - (defaultKeys.length - 1) * columnSpacing)
    // Room the applications leave to the global menu: what it needs, up to 260 px, and
    // nothing when the application has no menu. It grows at once. It shrinks a moment later,
    // because the menu is empty while the focus moves from one application to the next, and
    // not at all while another screen has the focus: the list would change under no one's hand.
    readonly property real wantedMenuReserve: Math.ceil(Math.min(260, globalMenu.naturalWidth))
    property real menuReserve: 0
    function settleMenuReserve() {
        if (wantedMenuReserve >= menuReserve) {
            shrinkReserve.stop();
            menuReserve = wantedMenuReserve;
        } else if (barWindow.isFocused) {
            shrinkReserve.restart();
        } else {
            shrinkReserve.stop();
        }
    }
    onWantedMenuReserveChanged: settleMenuReserve()
    Connections {
        target: left.barWindow
        function onIsFocusedChanged() {
            left.settleMenuReserve();
        }
        function onTaskWorkspaceNameChanged() {
            left.settleMenuReserve();
        }
    }
    Timer {
        id: shrinkReserve
        interval: 400
        onTriggered: left.menuReserve = left.wantedMenuReserve
    }
    signal launcherRequested
    signal logoMenuRequested(var item)
    signal workspaceNameMenuRequested(var item)
    signal windowsRequested
    signal workspaceLayoutMenuRequested(var item)
    signal workspaceLayoutHoverChanged(bool inside)
    signal activationRequested
    signal contextMenuRequested(var target, real positionX)
    signal desktopActionRequested(string action, var item)
    columns: defaultKeys.length
    rows: 1
    columnSpacing: Appearance.barControlSpacing
    rowSpacing: 0
    height: Appearance.barControlHeight

    function columnFor(key) {
        return orderedKeys.indexOf(key);
    }
    function hasControlAt(x, y) {
        return children.some(child => child.reorderKey !== undefined && child.visible && x >= child.x && x < child.x + child.width && y >= child.y && y < child.y + child.height);
    }
    function drop(key, positionX) {
        const candidates = children.filter(child => child.reorderKey !== undefined && child.reorderKey !== key && child.visible).sort((a, b) => a.x - b.x);
        const next = candidates.find(child => positionX < child.x + child.width / 2);
        const before = next ? next.reorderKey : "";
        Qt.callLater(() => BarLayout.move(key, before, left.defaultKeys, "left", barWindow.screen.name));
    }
    WorkspaceGroup {
        id: workspaces
        onWindowsRequested: left.windowsRequested()
        barWindow: left.barWindow
        onLauncherRequested: left.launcherRequested()
        onLogoMenuRequested: item => left.logoMenuRequested(item)
        onWorkspaceNameMenuRequested: item => left.workspaceNameMenuRequested(item)
    }
    BarReorderItem {
        id: logoSlot
        reorderKey: "left:arch"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Loader {
            sourceComponent: workspaces.logoComponent
        }
    }
    BarReorderItem {
        id: spacesSlot
        reorderKey: "left:workspaces"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Loader {
            sourceComponent: workspaces.workspacesComponent
        }
    }
    BarReorderItem {
        id: nameSlot
        reorderKey: "left:workspace-name"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Loader {
            sourceComponent: workspaces.nameComponent
        }
    }
    BarReorderItem {
        id: layoutSlot
        reorderKey: "left:layout"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: WorkspaceLayoutButton {
            layoutState: left.workspaceLayouts
            onMenuRequested: item => left.workspaceLayoutMenuRequested(item)
            onHoverChanged: inside => left.workspaceLayoutHoverChanged(inside)
        }
    }
    BarReorderItem {
        id: separatorSlot
        reorderKey: "left:separator"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Text {
            renderType: Text.CurveRendering
            text: "|"
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
            height: Appearance.barControlHeight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            width: 8
        }
    }
    BarReorderItem {
        id: notesSlot
        reorderKey: "left:notes"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        visible: workspaces.occupiedSpecials.includes("special:notes")
        control: Loader {
            sourceComponent: workspaces.notesComponent
        }
    }
    BarReorderItem {
        id: todosSlot
        reorderKey: "left:todos"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        onDropped: (key, positionX) => left.drop(key, positionX)
        visible: workspaces.occupiedSpecials.includes("special:todos")
        control: Loader {
            sourceComponent: workspaces.todosComponent
        }
    }
    BarReorderItem {
        id: extraSpecialsSlot
        reorderKey: "left:extra-specials"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        visible: workspaces.extraSpecials.length > 0
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Loader {
            sourceComponent: workspaces.extraSpecialsComponent
        }
    }
    BarReorderItem {
        reorderKey: "left:applications"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        visible: tasks.hasApps
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: Item {
            id: tasks
            readonly property bool hasApps: DesktopStyle.bottom ? bottomTasks.hasApps : currentTasks.hasApps
            implicitWidth: DesktopStyle.bottom ? bottomTasks.implicitWidth : currentTasks.implicitWidth
            height: Appearance.barControlHeight
            Taskbar {
                id: currentTasks
                visible: !DesktopStyle.bottom
                availableWidth: Math.max(0, left.contentBudget - left.menuReserve)
                barWindow: left.barWindow
                desktop: left.desktop
                onActivationRequested: left.activationRequested()
                onContextMenuRequested: (target, positionX) => left.contextMenuRequested(target, positionX)
            }
            BottomTasks {
                id: bottomTasks
                visible: DesktopStyle.bottom
                width: implicitWidth
                availableWidth: Math.max(0, left.contentBudget - 120)
                barWindow: left.barWindow
                desktop: left.desktop
            }
        }
    }
    BarReorderItem {
        reorderKey: "left:menu"
        column: left.columnFor(reorderKey)
        reorderSurface: left
        visible: globalMenu.items.length > 0 && globalMenu.availableWidth >= 30
        onDropped: (key, positionX) => left.drop(key, positionX)
        control: GlobalMenuBar {
            id: globalMenu
            availableWidth: Math.max(0, left.contentBudget - tasks.implicitWidth)
            barWindow: left.barWindow
            menus: left.menus
            desktopMenus: left.desktopMenus
            onDesktopActionRequested: (action, item) => left.desktopActionRequested(action, item)
        }
    }
}
