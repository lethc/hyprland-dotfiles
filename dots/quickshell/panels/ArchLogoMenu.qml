pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu

    signal shortcutsRequested

    required property var barWindow
    property real positionX: 8

    anchor.rect.x: Math.max(6, Math.min(positionX, barWindow.width - implicitWidth - 6))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 4)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: content.implicitHeight + 12
    implicitWidth: 216
    visible: false

    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12

        Column {
            id: content

            spacing: 2
            width: parent.width - 12
            x: 6
            y: 6

            Text {
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                height: 24
                leftPadding: 8
                text: Language.t("Color del logo de Arch")
                verticalAlignment: Text.AlignVCenter
                width: parent.width
            }
            Repeater {
                model: [
                    {
                        mode: "theme",
                        label: Language.t("Seguir los colores")
                    },
                    {
                        mode: "original",
                        label: Language.t("Azul original de Arch")
                    }
                ]

                Rectangle {
                    id: row

                    required property var modelData

                    color: mouse.containsMouse ? Theme.accent : "transparent"
                    height: 24
                    radius: DesktopStyle.i3 ? 0 : 4
                    width: content.width

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: "check"
                        visible: AppearanceSettings.archLogoMode === row.modelData.mode
                        x: 5
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: row.modelData.label
                        x: 28
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        enabled: AppearanceSettings.ready
                        hoverEnabled: true

                        onClicked: {
                            AppearanceSettings.setArchLogoMode(row.modelData.mode);
                            if (!AppearanceSettings.error)
                                menu.visible = false;
                        }
                    }
                }
            }
            DesktopButton {
                width: content.width
                text: Language.t("Atajos de Hyprland…")
                onClicked: {
                    menu.visible = false;
                    Qt.callLater(() => menu.shortcutsRequested());
                }
            }
            Text {
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                leftPadding: 6
                text: AppearanceSettings.error
                visible: text.length > 0
                width: parent.width - 12
                wrapMode: Text.Wrap
            }
        }
    }
}
