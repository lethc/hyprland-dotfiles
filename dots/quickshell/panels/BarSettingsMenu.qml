pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu
    required property var barWindow
    property real positionX: 8
    signal settingsRequested
    signal controlsRequested
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 280
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    visible: false
    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12
        focus: true
        Keys.onEscapePressed: menu.visible = false
        Column {
            id: content
            x: 6
            y: 6
            width: parent.width - 12
            spacing: 2
            Text {
                width: parent.width
                height: 24
                leftPadding: 8
                verticalAlignment: Text.AlignVCenter
                text: DesktopStyle.bottom ? Language.tr("Barra inferior", "Taskbar") : Language.t(BarLayout.unlocked ? "Barra superior · edición" : "Barra superior · bloqueada")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
            Repeater {
                model: [
                    {icon:"settings", name:Language.tr("Ajustes del escritorio…", "Desktop settings…"),action:"desktop"},
                    {
                        icon: BarLayout.unlocked ? "lock" : "drag_indicator",
                        name: Language.t(BarLayout.unlocked ? "Bloquear posición de los elementos" : "Permitir mover los elementos"),
                        action: "lock"
                    },
                    {
                        icon: "add_circle",
                        name: Language.tr("Añadir controles a la barra…", "Add controls to menu bar…"),
                        action: "controls"
                    },
                    {
                        icon: "restart_alt",
                        name: Language.t("Restablecer el orden"),
                        action: "reset"
                    }
                ]
                Rectangle {
                    id: row
                    required property var modelData
                    width: content.width
                    height: 26
                    radius: DesktopStyle.i3 ? 0 : 4
                    color: Appearance.menuFill(mouse.containsMouse, mouse.containsMouse ? Appearance.hover : "transparent")
                    opacity: BarLayout.ready ? 1 : 0.5
                    Text {
                        x: 7
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.icon
                        color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                    }
                    Text {
                        x: 30
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.name
                        color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: BarLayout.ready
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const action = row.modelData.action;
                            menu.visible = false;
                            Qt.callLater(() => {
                                if (action === "desktop") menu.settingsRequested();
                                else if (action === "lock")
                                    BarLayout.setUnlocked(!BarLayout.unlocked);
                                else if (action === "controls")
                                    menu.controlsRequested();
                                else {
                                    ControlCenter.resetMonitorBar(barWindow.screen.name);
                                    BarLayout.resetMonitor(barWindow.screen.name);
                                    BarLayout.resetOrder();
                                }
                            });
                        }
                    }
                }
            }
            Rectangle {
                x: 6
                width: content.width - 12
                height: 1
                color: Appearance.divider
            }
            Text {
                width: content.width
                height: 26
                leftPadding: 8
                verticalAlignment: Text.AlignVCenter
                text: Language.tr("Apariencia de la barra", "Bar appearance")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
            Repeater {
                model: [
                    {
                        mode: "standard",
                        label: Language.tr("Estándar", "Standard")
                    },
                    {
                        mode: "transparent",
                        label: Language.tr("Transparente con blur", "Transparent with blur")
                    },
                    {
                        mode: "clear",
                        label: Language.tr("Transparente sin blur", "Transparent without blur")
                    }
                ]
                Rectangle {
                    id: materialRow
                    required property var modelData
                    // What the bars show: "clear" yields to blur while the wallpaper cannot carry the text.
                    readonly property bool selected: BarBackdropState.material === modelData.mode
                    readonly property bool blocked: modelData.mode === "clear" && BarBackdropState.clearBlocked
                    objectName: "bar-material-" + modelData.mode
                    width: content.width
                    height: 28
                    radius: DesktopStyle.i3 ? 0 : 6
                    color: Appearance.menuFill(materialMouse.containsMouse || activeFocus, materialMouse.containsMouse || activeFocus ? Appearance.hover : "transparent")
                    enabled: AppearanceSettings.ready && !blocked
                    opacity: AppearanceSettings.ready ? (blocked ? .45 : 1) : .5
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: materialMouse.choose()
                    Keys.onSpacePressed: materialMouse.choose()
                    Keys.onReturnPressed: materialMouse.choose()
                    Text {
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: materialRow.blocked ? "lock" : "check"
                        visible: materialRow.selected || materialRow.blocked
                        color: Appearance.menuInk(materialMouse.containsMouse || materialRow.activeFocus, Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                    }
                    Text {
                        x: 30
                        anchors.verticalCenter: parent.verticalCenter
                        text: materialRow.modelData.label
                        color: Appearance.menuInk(materialMouse.containsMouse || materialRow.activeFocus, Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: materialMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function choose() {
                            if (!AppearanceSettings.ready)
                                return;
                            AppearanceSettings.setBarMaterial(materialRow.modelData.mode);
                            if (!AppearanceSettings.error)
                                menu.visible = false;
                        }
                        onClicked: choose()
                    }
                }
            }
            Text {
                objectName: "bar-material-blocked-hint"
                width: parent.width - 12
                x: 6
                visible: BarBackdropState.clearBlocked
                text: Language.tr("«Sin blur» no está disponible con este fondo: el texto no se leería.", "“Without blur” is unavailable on this wallpaper: the text could not be read.")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width - 12
                x: 6
                visible: !!AppearanceSettings.error
                text: Language.t(AppearanceSettings.error)
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
            Text {
                width: parent.width - 12
                x: 6
                visible: !!BarLayout.error
                text: BarLayout.error
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
