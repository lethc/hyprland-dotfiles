pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../core/BarPreview.js" as Preview
import "../../core/BarIslands.js" as Islands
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
        const name = workspaces.labelFor(workspace);
        const apps = Hyprland.toplevels.values.filter(w => w.workspace?.name === workspace && w.wayland)
            .map(w => DesktopEntries.heuristicLookup(w.wayland.appId)?.name || w.wayland.appId).join(" · ");
        const items = Preview.leftItems(Language.english, name, apps, globalMenu.items.slice(0, 3).map(item => item.label).join(" "));
        return DesktopStyle.skyline ? items.map(item => Object.assign(item, {look: lookOf(item.key)})) : items;
    }
    // What the preview in Settings needs to draw them (BarPreviewPiece).
    function lookOf(key) {
        if (key === "left:workspaces") {
            const layout = workspaceLayouts.selected;
            return {
                kind: "spaces", current: barWindow.taskWorkspaceName, area: workspaces.area, layout: {name: layout.name, shortName: layout.shortName, icon: layout.icon},
                spaces: workspaces.segmentNames.split("\n").filter(name => name).map(name => ({
                            name: name, label: workspaces.labelFor(name), icon: workspaces.specialIcons[name] || "", windows: workspaces.windowsOn(name)
                        }))
            };
        }
        if (key === "left:applications")
            return {
                kind: "apps", named: currentTasks.namedIndex,
                apps: currentTasks.windows.filter(window => window).map(window => ({
                            name: currentTasks.appName(window), icon: desktop.windowIcon(window.appId), width: currentTasks.itemWidth(window), active: window.activated
                        }))
            };
        return key === "left:menu" ? {kind: "menu", labels: Array.from(globalMenu.items).map(item => item.label)} : null;
    }
    readonly property var islands: Appearance.barIslands ? Islands.islands(orderedKeys) : []
    function leadFor(key) {
        return Appearance.barIslands ? Islands.lead(orderedKeys, key, columnSpacing, false) : 0;
    }
    function trailFor(key) {
        return Appearance.barIslands ? Islands.trail(orderedKeys, key) : 0;
    }
    readonly property real islandRoom: orderedKeys.reduce((sum, key) => sum + leadFor(key) + trailFor(key), 0)
    function publishPreview() {
        if (!previewItems.length)
            return;
        BarLayout.publishPreview(barWindow.screen.name, "left", orderedKeys.map(key => previewItems.find(item => item.key === key)));
    }
    Connections{target:DesktopStyle;function onStyleNameChanged(){Qt.callLater(left.publishPreview);}}
    onPreviewItemsChanged: Qt.callLater(publishPreview)
    onOrderedKeysChanged: Qt.callLater(publishPreview)
    Component.onCompleted: Qt.callLater(publishPreview)
    readonly property real chromeWidth: logoSlot.implicitWidth + spacesSlot.implicitWidth
    readonly property real contentBudget: Math.max(0, availableWidth - chromeWidth - islandRoom - (defaultKeys.length - 1) * columnSpacing)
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
    signal workspaceLayoutMenuToggled(var item)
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
        desktop: left.desktop
        layoutState: left.workspaceLayouts
        onLayoutMenuRequested: item => left.workspaceLayoutMenuRequested(item)
        onLayoutHoverChanged: inside => left.workspaceLayoutHoverChanged(inside)
        onLayoutMenuToggled: item => left.workspaceLayoutMenuToggled(item)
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
