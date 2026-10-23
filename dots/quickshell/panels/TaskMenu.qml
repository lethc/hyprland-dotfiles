pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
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
    anchor.rect.y: barWindow.height + 6 // Top bar: open below the bar.
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: 88
    implicitWidth: 210
    visible: false

    onClientChanged: {
        if (!client)
            visible = false;
    }

    GlassSurface {
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        radius: 9

        Column {
            spacing: 2
            x: 6
            y: 6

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

                    color: mouse.pressed ? Theme.pressed : mouse.containsMouse ? Theme.accent : "transparent"
                    height: 24
                    radius: 5
                    width: 198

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
                            color: mouse.containsMouse ? Theme.onAccent : Theme.accent
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            text: parent.parent.modelData.icon
                        }
                        Text {
                            color: mouse.containsMouse ? Theme.onAccent : Theme.text
                            font.family: "Google Sans Flex"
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
