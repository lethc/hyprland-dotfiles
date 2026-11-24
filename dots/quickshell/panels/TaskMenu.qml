pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu

    required property var barWindow
    readonly property var client: Hyprland.toplevels.values.find(w => w.wayland === target) ?? null
    required property var dockState
    property real positionX: 0
    property var target: null

    function run(action) {
        if (!client) {
            visible = false;
            return;
        }
        if (action === "minimize") {
            visible = false;
            dockState.minimize(client);
            return;
        }
        const address = client.address.startsWith("0x") ? client.address : "0x" + client.address;
        if (!/^0x[0-9a-fA-F]+$/.test(address))
            return;
        const selector = '"address:' + address + '"';
        // An explicit selector prevents acting on an unrelated focused window.
        const command = 'if hl.get_window(' + selector + ') ~= nil then hl.dispatch(hl.dsp.window.' + action + '({ window = ' + selector + (action === "float" ? ', action = "toggle"' : '') + ' })) end';
        visible = false;
        Language.execDetached(["hyprctl", "eval", command]);
    }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6) // Top bar: open below the bar.
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: DesktopStyle.deepin ? 98 : 110
    implicitWidth: 246
    visible: false

    onClientChanged: {
        if (!client)
            visible = false;
    }

    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        legacyRadius: 12

        Column {
            spacing: 2
            width: parent.width - 16
            x: 8
            y: 8

            Repeater {
                model: [
                    {
                        text: Language.t("Minimizar en el dock"),
                        icon: "remove",
                        action: "minimize"
                    },
                    {
                        text: Language.t("Alternar flotante"),
                        icon: "picture_in_picture",
                        action: "float"
                    },
                    {
                        text: Language.t("Cerrar ventana"),
                        icon: "close",
                        action: "close"
                    }
                ]

                Rectangle {
                    required property var modelData

                    color: Appearance.menuFill(mouse.containsMouse, mouse.pressed ? Appearance.pressed : mouse.containsMouse ? Appearance.hover : "transparent")
                    height: DesktopStyle.deepin ? 26 : 30
                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.deepin ? 5 : 8)
                    width: parent.width

                    Behavior on color {
                        ColorAnimation {
                            duration: mouse.pressed ? 0 : 100
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        x: 10

                        Text {
                            color: Appearance.menuInk(mouse.containsMouse, Theme.muted)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            text: parent.parent.modelData.icon
                        }
                        Text {
                            color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: parent.parent.modelData.text
                        }
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: menu.run(parent.modelData.action)
                    }
                }
            }
        }
    }
}
