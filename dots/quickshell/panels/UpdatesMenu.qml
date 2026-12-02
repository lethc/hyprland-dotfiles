pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu
    required property var barWindow
    required property var state
    property real positionX: 8
    anchor.window: barWindow
    anchor.rect.x: Math.max(6, Math.min(positionX, barWindow.width - implicitWidth - 6))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 260
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    visible: false

    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12
        BusyCursor { busy: menu.state.busy }
        focus: true
        Keys.onEscapePressed: menu.visible = false
        Column {
            id: content
            x: 6; y: 6; width: parent.width - 12
            spacing: 2
            Text {
                width: parent.width; height: 26; leftPadding: 8
                text: Language.t("Contador de actualizaciones")
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [{mode: "total", label: Language.t("Un solo contador (total)")},
                    {mode: "sources", label: Language.t("Separar Arch y AUR")}]
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool selected: AppearanceSettings.updatesCountMode === modelData.mode
                    width: content.width; height: 30; radius: DesktopStyle.i3 ? 0 : 4
                    color: Appearance.menuFill(mouse.containsMouse || activeFocus, mouse.containsMouse ? Appearance.hover : "transparent")
                    enabled: AppearanceSettings.ready
                    opacity: enabled ? 1 : 0.5
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: mouse.choose()
                    Keys.onSpacePressed: mouse.choose()
                    Keys.onReturnPressed: mouse.choose()
                    border.color: activeFocus ? Theme.accent : "transparent"
                    Text {
                        x: 5; anchors.verticalCenter: parent.verticalCenter
                        text: "check"; visible: row.selected
                        color: Appearance.menuInk(mouse.containsMouse || row.activeFocus, Theme.text)
                        font.family: "Material Symbols Rounded"; font.pixelSize: 15
                    }
                    Text {
                        x: 28; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label
                        color: Appearance.menuInk(mouse.containsMouse || row.activeFocus, Theme.text)
                        font.family: Appearance.uiFont; font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function choose() {
                            if (!AppearanceSettings.ready) return;
                            AppearanceSettings.setUpdatesCountMode(row.modelData.mode);
                            if (!AppearanceSettings.error) menu.visible = false;
                        }
                        onClicked: choose()
                    }
                }
            }
            Rectangle {
                width: parent.width - 12; x: 6; height: 1
                color: Appearance.divider
            }
            StatusTile {
                width: parent.width; implicitHeight: 30
                hoverFill: DesktopStyle.deepin ? Theme.accent : Appearance.hover
                hoverInk: DesktopStyle.deepin ? Appearance.menuAccentInk : Theme.text
                icon: menu.state.busy ? "hourglass_empty" : "refresh"
                label: menu.state.busy ? Language.t("Comprobando…") : Language.t("Comprobar ahora")
                interactive: !menu.state.busy && !menu.state.upgrading
                activeFocusOnTab: interactive
                outline: activeFocus ? Theme.accent : "transparent"
                Accessible.name: label
                Keys.onSpacePressed: if (interactive) clicked()
                Keys.onReturnPressed: if (interactive) clicked()
                onClicked: { menu.state.refresh(true); menu.visible = false; }
            }
            StatusTile {
                width: parent.width; implicitHeight: 30
                hoverFill: DesktopStyle.deepin ? Theme.accent : Appearance.hover
                hoverInk: DesktopStyle.deepin ? Appearance.menuAccentInk : Theme.text
                icon: menu.state.upgrading ? "hourglass_empty" : "system_update_alt"
                label: menu.state.upgrading ? menu.state.upgradeLabel : Language.tr("Actualizar", "Update")
                interactive: !menu.state.busy && !menu.state.upgrading
                activeFocusOnTab: interactive
                outline: activeFocus ? Theme.accent : "transparent"
                Accessible.name: label
                Keys.onSpacePressed: if (interactive) clicked()
                Keys.onReturnPressed: if (interactive) clicked()
                onClicked: { menu.state.upgrade(""); menu.visible = false; }
            }
            Text {
                width: parent.width - 12; leftPadding: 6
                visible: text.length > 0
                text: Language.t(AppearanceSettings.error)
                color: Theme.red
                font.family: Appearance.uiFont; font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
