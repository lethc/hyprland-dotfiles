pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

// Hover menus cannot request an xdg_popup grab: hover supplies no click serial.
PopupWindow {
    id: menu
    required property var barWindow
    required property var state
    property real positionX: 8
    property bool floatingOptions: false
    property bool triggerHovered: false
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
    }
    Connections {
        target: menu.state
        function onContextKeyChanged() { menu.visible = false; }
        function onBusyChanged() { if (!menu.state.busy) closeDelay.restart(); }
    }
    Timer {
        id: closeDelay
        interval: 300
        onTriggered: if (!menu.triggerHovered && !menu.hovered && !menu.state.busy)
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
                        text: (AppearanceSettings.snapFlush ? "✓  " : "") + Language.tr("Snap sin márgenes ni esquinas", "Edge-to-edge Snap")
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
