pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

Item {
    id: menuBar

    readonly property bool activeHere: barWindow.isFocused && menus.active?.workspace?.name === barWindow.taskWorkspaceName
    property real availableWidth: 0
    required property var barWindow
    required property var desktopMenus
    readonly property var currentMenus: desktopMenus.available ? desktopMenus : applicationMenus
    readonly property var items: desktopMenus.available ? desktopMenus.items : activeHere ? applicationMenus.items : []

    // What the whole menu takes, whatever room it has now.
    readonly property real naturalWidth: items.reduce((sum, item) => sum + metrics.advanceWidth(item.label) + 20, 0)

    signal desktopActionRequested(string action, var item)
    readonly property var layout: {
        const widths = items.map(item => metrics.advanceWidth(item.label) + 20);
        const total = widths.reduce((sum, value) => sum + value, 0);
        const budget = Math.max(0, availableWidth);
        if (total <= budget)
            return {
                count: items.length,
                overflow: false,
                width: total
            };
        let used = 0;
        let count = 0;
        while (count < widths.length && used + widths[count] + 30 <= budget)
            used += widths[count++];
        return {
            count: count,
            overflow: budget >= 30,
            width: budget >= 30 ? used + 30 : 0
        };
    }
    readonly property bool menuOpen: popup.visible
    required property var menus

    Connections{target:DesktopStyle;function onStyleNameChanged(){popup.visible=false;}}
    function closeMenu() {
        popup.visible = false;
    }
    function hoverMenu(item, source) {
        // Hover joins an existing session; never launch a top-level action or
        // request another Wayland grab without a click serial.
        if (!popup.visible || popup.rootId === (item?.id ?? -1) || (item && (!item.enabled || !item.submenu)))
            return;
        popup.openMenu(item, source.mapToItem(barWindow.contentItem, 0, 0).x);
    }
    function openMenu(item, source) {
        if (popup.visible && popup.rootId === (item?.id ?? -1))
            popup.visible = false;
        else
            popup.openMenu(item, source.mapToItem(barWindow.contentItem, 0, 0).x);
    }

    height: Appearance.barControlHeight
    visible: width > 0 && items.length > 0
    width: layout.width

    onActiveHereChanged: popup.visible = false
    onCurrentMenusChanged: popup.visible = false

    FontMetrics {
        id: metrics

        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    Row {
        Repeater {
            model: menuBar.items.slice(0, menuBar.layout.count)

            Rectangle {
                id: button

                required property var modelData

                color: popup.visible && popup.rootId === modelData.id ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : mouse.containsMouse ? Appearance.hover : "transparent"
                height: Appearance.barControlHeight
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : DesktopStyle.skyline ? 4 : height / 2)
                width: label.implicitWidth + 20

                SurfaceEdge {
                    anchors.fill: parent
                    radius: button.radius
                    strength: .5
                    visible: !DesktopStyle.kali && (mouse.containsMouse || (popup.visible && popup.rootId === button.modelData.id))
                }
                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
                Text {
                    renderType: Text.CurveRendering
                    id: label

                    anchors.centerIn: parent
                    color: !button.modelData.enabled ? Theme.muted : DesktopStyle.kali && popup.visible && popup.rootId === button.modelData.id ? Appearance.menuAccentInk : Theme.text
                    font: metrics.font
                    text: button.modelData.label
                    textFormat: Text.PlainText
                }
                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: button.modelData.enabled
                    hoverEnabled: true

                    onEntered: menuBar.hoverMenu(button.modelData, button)
                    onClicked: menuBar.openMenu(button.modelData, button)
                }
            }
        }
        Rectangle {
            id: overflow

            color: popup.visible && popup.rootId === -1 ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : overflowMouse.containsMouse ? Appearance.hover : "transparent"
            height: Appearance.barControlHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : DesktopStyle.skyline ? 4 : height / 2)
            visible: menuBar.layout.overflow
            width: 30

            SurfaceEdge {
                anchors.fill: parent
                radius: overflow.radius
                strength: .5
                visible: !DesktopStyle.kali && (overflowMouse.containsMouse || (popup.visible && popup.rootId === -1))
            }
            Behavior on color {
                ColorAnimation {
                    duration: 120
                }
            }
            Text {
                renderType: Text.CurveRendering
                anchors.centerIn: parent
                color: DesktopStyle.kali && popup.visible && popup.rootId === -1 ? Appearance.menuAccentInk : Theme.text
                font.family: "Material Symbols Rounded"
                font.pixelSize: 16
                text: "more_horiz"
            }
            MouseArea {
                id: overflowMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onEntered: menuBar.hoverMenu(null, overflow)
                onClicked: menuBar.openMenu(null, overflow)
            }
        }
    }
    // The shared native grab allows the parent bar to receive pointer motion.
    // Observe presses elsewhere on that surface without consuming the click.
    TapHandler {
        parent: menuBar.barWindow.contentItem
        enabled: popup.visible
        acceptedButtons: Qt.AllButtons
        onPressedChanged: {
            if (!pressed)
                return;
            const local = menuBar.mapFromItem(parent, point.position.x, point.position.y);
            if (local.x < 0 || local.y < 0 || local.x >= menuBar.width || local.y >= menuBar.height)
                menuBar.closeMenu();
        }
    }
    MenuWithShortcuts {
        id: applicationMenus
        source: menuBar.menus
        onShortcutsRequested: menuBar.desktopActionRequested("shortcuts", menuBar)
    }
    GlobalMenuPopup {
        id: popup

        barWindow: menuBar.barWindow
        menus: menuBar.currentMenus
    }
    Connections {
        target: menuBar.desktopMenus

        function onActionRequested(action) {
            menuBar.desktopActionRequested(action, menuBar);
        }
    }
}
