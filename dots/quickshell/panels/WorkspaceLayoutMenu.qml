pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"

// The layouts of the current workspace. On hover it closes when the pointer leaves, and has no
// xdg_popup grab: hover supplies no click serial. From a click (`pinned`) it stays until a
// choice or a click outside, which a Hyprland focus grab reports.
PopupWindow {
    id: menu
    required property var barWindow
    required property var state
    property real positionX: 8
    property bool floatingOptions: false
    property bool triggerHovered: false
    property bool pinned: false
    property real dismissedAt: 0
    // The click outside that closed it may be the one on its own button.
    function justDismissed() {
        return Date.now() - dismissedAt < 350;
    }
    readonly property bool hovered: pointer.hovered
    anchor.window: barWindow
    anchor.rect.x: Math.max(6, Math.min(positionX, barWindow.width - implicitWidth - 6))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 272
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    grabFocus: false
    visible: false
    onHoveredChanged: closeDelay.restart()
    onTriggerHoveredChanged: closeDelay.restart()
    onVisibleChanged: if (visible) {
        state.refresh();
        closeDelay.restart();
        // Wait for the backing surface; an earlier grab whitelists nothing.
        Qt.callLater(() => grab.active = menu.visible && menu.pinned);
    } else {
        grab.active = false;
    }
    HyprlandFocusGrab {
        id: grab
        windows: [menu]
        onCleared: {
            menu.dismissedAt = Date.now();
            menu.visible = false;
        }
    }
    Connections {
        target: menu.state
        function onContextKeyChanged() { menu.visible = false; }
        function onBusyChanged() {
            if (menu.state.busy)
                return;
            if (menu.pinned && !menu.state.error)
                menu.visible = false;
            closeDelay.restart();
        }
    }
    Timer {
        id: closeDelay
        interval: 300
        onTriggered: if (!menu.pinned && !menu.triggerHovered && !menu.hovered && !menu.state.busy)
            menu.visible = false
    }
    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12
        BusyCursor { busy: menu.state.busy }
        HoverHandler { id: pointer }
        Column {
            id: content
            x: 6
            y: 6
            width: parent.width - 12
            spacing: 2
            Text {
                width: parent.width
                height: 26
                leftPadding: 8
                text: Language.t("Layout del workspace")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: menu.state.layouts
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool selected: menu.state.mode === modelData.id
                    width: content.width
                    height: 46 + (modelData.id === "auto" && menu.floatingOptions ? 34 : 0)
                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.deepin ? 5 : 9)
                    color: Appearance.menuFill(mouse.containsMouse, mouse.containsMouse ? Appearance.hover : row.selected ? Appearance.selection : "transparent")
                    opacity: menu.state.busy ? 0.55 : 1
                    Accessible.name: modelData.name
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: selected
                    Accessible.onPressAction: mouse.choose()
                    Text {
                        x: 8
                        y: (46-height)/2
                        text: row.selected ? "check" : row.modelData.icon
                        color: Appearance.menuInk(mouse.containsMouse, row.selected ? Theme.accent : Theme.muted)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                    }
                    Column {
                        x: 34
                        y: (46-height)/2
                        spacing: 2
                        Text {
                            text: row.modelData.name
                            color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            font.bold: row.selected
                        }
                        Text {
                            text: row.modelData.detail
                            color: Appearance.menuInk(mouse.containsMouse, Theme.muted)
                            font.family: Appearance.uiFont
                            font.pixelSize: 10
                        }
                    }
                    DesktopButton {
                        anchors.right: parent.right; anchors.rightMargin: 4
                        y: 10; width: 26; height: 26
                        visible: row.modelData.id === "auto"
                        text: menu.floatingOptions ? "⌄" : "›"
                        onClicked: menu.floatingOptions = !menu.floatingOptions
                        z: 2
                    }
                    DesktopButton {
                        x: 28; y: 46; width: parent.width-34; height: 30
                        visible: row.modelData.id === "auto" && menu.floatingOptions
                        enabled: AppearanceSettings.ready
                        text: (AppearanceSettings.snapFlush ? "✓  " : "") + Language.tr("Snap sin márgenes", "Edge-to-edge Snap")
                        onClicked: AppearanceSettings.setSnapFlush(!AppearanceSettings.snapFlush)
                        z: 2
                    }
                    MouseArea {
                        id: mouse
                        width: parent.width
                        height: 46
                        hoverEnabled: true
                        enabled: !menu.state.busy
                        cursorShape: Qt.PointingHandCursor
                        function choose() { menu.state.choose(row.modelData.id); }
                        onClicked: choose()
                    }
                }
            }
            Rectangle {
                visible: DesktopStyle.skyline
                width: content.width - 12
                x: 6
                height: 1
                color: Appearance.divider
            }
            // The plans of the Skyline bar have no name: its style is in Settings.
            Rectangle {
                id: numberRow
                objectName: "workspace-number"
                visible: DesktopStyle.skyline
                width: content.width
                height: 32
                radius: 9
                color: Appearance.menuFill(numberMouse.containsMouse, numberMouse.containsMouse ? Appearance.hover : "transparent")
                opacity: AppearanceSettings.ready ? 1 : .5
                Accessible.name: numberLabel.text
                Accessible.role: Accessible.CheckBox
                Accessible.checked: AppearanceSettings.workspaceNameShown
                Accessible.onPressAction: numberMouse.toggle()
                Text {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: AppearanceSettings.workspaceNameShown ? "check" : "tag"
                    color: Appearance.menuInk(numberMouse.containsMouse, AppearanceSettings.workspaceNameShown ? Theme.accent : Theme.muted)
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 18
                }
                Text {
                    id: numberLabel
                    x: 34
                    anchors.verticalCenter: parent.verticalCenter
                    text: Language.tr("Mostrar el número en la barra", "Show the number in the bar")
                    color: Appearance.menuInk(numberMouse.containsMouse, Theme.text)
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                MouseArea {
                    id: numberMouse
                    anchors.fill: parent
                    enabled: AppearanceSettings.ready
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function toggle() {
                        AppearanceSettings.setWorkspaceNameStyle("workspaceNameShown", !AppearanceSettings.workspaceNameShown);
                    }
                    onClicked: toggle()
                }
            }
            Text {
                width: parent.width - 12
                x: 6
                visible: text.length > 0
                text: menu.state.error
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
