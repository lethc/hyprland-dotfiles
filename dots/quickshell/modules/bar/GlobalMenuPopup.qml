pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// One native popup owns the whole cascade: hover needs no new popup grab or
// input serial. Keep ids rather than stale JSON objects as apps update menus.
PopupWindow {
    id: popup

    required property var barWindow
    readonly property real menuWidth: Math.min(barWindow.width - 16, Math.max(1, levels.length) * step - 3)
    readonly property real menuHeight: Math.min(maximumHeight, Math.max(60, ...levels.map(level => level.y + (level.entries.length ? 40 : 82) + level.entries.reduce((height, item) => height + (item.separator ? 9 : 26), 0))))
    readonly property real menuX: Math.max(8, Math.min(rootX - (growLeft ? menuWidth - columnWidth : 0), barWindow.width - menuWidth - 8))
    readonly property real columnWidth: Math.min(280, barWindow.width - 16)
    property var expandedIds: []
    readonly property bool growLeft: rootX > (barWindow.width - columnWidth) / 2
    readonly property var levels: {
        const root = menus.items.find(item => item.id === rootId);
        if (rootId >= 0 && !root)
            return [];
        let entries = root ? root.children : menus.items;
        const result = [
            {
                title: root?.label || Language.t("Menú de la aplicación"),
                entries: entries,
                y: 0
            }
        ];
        for (let i = 0; i < expandedIds.length; ++i) {
            const item = entries.find(entry => entry.id === expandedIds[i]);
            if (!item?.submenu || !item.enabled)
                break;
            entries = item.children;
            result.push({
                title: item.label,
                entries: entries,
                y: offsets[i] || 0
            });
        }
        return result;
    }
    readonly property real maximumHeight: Math.max(100, barWindow.screen.height - barWindow.height - 24)
    required property var menus
    property var offsets: []
    property int openedToken: -1
    property real positionX: 0
    property int rootId: -1
    readonly property real rootX: Math.max(8, Math.min(positionX, barWindow.width - columnWidth - 8))
    readonly property real step: columnWidth + 3

    function closeLevels() {
        trim(0);
        if (openedToken === menus.token && rootId >= 0)
            menus.request("close", rootId);
        openedToken = -1;
        rootId = -1;
    }
    function openMenu(item, x) {
        closeLevels();
        positionX = x;
        openedToken = menus.token;
        if (item && !item.submenu) {
            visible = false;
            menus.request("trigger", item.id);
            return;
        }
        rootId = item?.id ?? -1;
        if (item)
            menus.request("open", item.id);
        visible = true;
    }
    function select(level, item, rowY) {
        if (!visible || openedToken !== menus.token || !item.enabled || item.separator)
            return;
        if (item.submenu && expandedIds[level] === item.id)
            return;
        if (!item.submenu && expandedIds.length <= level)
            return;
        if (item.submenu) {
            // Replace the branch without briefly removing its parent/child depth.
            const rowOffset = Math.max(0, Math.min(levels[level].y + rowY, maximumHeight - 160));
            if (openedToken === menus.token) {
                for (const id of expandedIds.slice(level).reverse())
                    menus.request("close", id);
            }
            offsets = offsets.slice(0, level).concat([rowOffset]);
            expandedIds = expandedIds.slice(0, level).concat([item.id]);
            menus.request("open", item.id);
        } else
            trim(level);
    }
    function trim(level) {
        if (openedToken === menus.token) {
            for (const id of expandedIds.slice(level).reverse())
                menus.request("close", id);
        }
        expandedIds = expandedIds.slice(0, level);
        offsets = offsets.slice(0, level);
    }

    // A JSON refresh or a new descendant must not reset a Repeater model and
    // destroy every visible ancestor. Only add/remove the changed depths.
    ListModel { id: columnRows }
    function syncColumns() {
        if (!columnRows)
            return;
        while (columnRows.count > levels.length)
            columnRows.remove(columnRows.count - 1);
        while (columnRows.count < levels.length)
            columnRows.append({depth: columnRows.count});
    }
    onLevelsChanged: syncColumns()
    Component.onCompleted: syncColumns()

    // Keep the native surface fixed for the complete menu session. Moving an
    // xdg_popup reuses its old buffer until the new configure/paint arrives.
    // Only the QML cascade moves, so category changes are painted atomically.
    anchor.rect.x: 0
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    anchor.window: barWindow
    color: "transparent"
    // An xdg_popup grab suppresses hover events on the parent bar in Qt.
    // Share the Hyprland grab instead, retaining dismissal outside both.
    grabFocus: false
    implicitHeight: maximumHeight
    implicitWidth: barWindow.width
    // Transparent space must not intercept input outside the visible cascade.
    mask: Region { item: cascade }
    objectName: "global-menu-popup"
    visible: false

    onVisibleChanged: {
        if (visible) {
            // Wait until PopupWindow creates its backing surface. Activating
            // earlier whitelists only the bar and leaves popup rows inert.
            Qt.callLater(() => {
                if (popup.visible)
                    menuGrab.active = true;
            });
        } else {
            menuGrab.active = false;
            closeLevels();
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        enabled: popup.visible
        onActivated: popup.visible = false
    }
    HyprlandFocusGrab {
        id: menuGrab
        windows: [popup.barWindow, popup]
        onCleared: popup.visible = false
    }
    Connections {
        function onAddressChanged() {
            popup.visible = false;
        }
        function onAvailableChanged() {
            if (!popup.menus.available)
                popup.visible = false;
        }
        function onTokenChanged() {
            popup.visible = false;
        }

        target: popup.menus
    }
    // For a very deep cascade on a small display, horizontal scrolling retains
    // access to ancestors while the newest level is brought into view.
    Flickable {
        id: cascade

        x: popup.menuX
        y: DesktopStyle.bottom ? popup.maximumHeight-height : 0
        width: popup.menuWidth
        height: popup.menuHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        contentHeight: height
        contentWidth: Math.max(width, popup.levels.length * popup.step - 3)
        flickableDirection: Flickable.HorizontalFlick

        onContentWidthChanged: contentX = popup.growLeft ? 0 : Math.max(0, contentWidth - width)

        MouseArea {
            height: cascade.height
            width: cascade.contentWidth

            onClicked: popup.visible = false
        }
        Repeater {
            model: columnRows

            GlobalMenuColumn {
                required property int depth
                readonly property var levelData: popup.levels[depth] || {title: "", entries: [], y: 0}
                objectName: "global-menu-column-" + depth
                entries: levelData.entries
                maximumHeight: popup.maximumHeight - y
                selectedId: popup.expandedIds[depth] ?? -1
                title: levelData.title
                width: popup.columnWidth
                x: (popup.growLeft ? popup.levels.length - 1 - depth : depth) * popup.step
                y: levelData.y

                onChosen: (item, rowY) => {
                    if (item.submenu)
                        popup.select(depth, item, rowY);
                    else {
                        popup.menus.request("trigger", item.id);
                        popup.visible = false;
                    }
                }
                onHovered: (item, rowY) => popup.select(depth, item, rowY)
                onScrolled: popup.trim(depth)
            }
        }
    }
}
