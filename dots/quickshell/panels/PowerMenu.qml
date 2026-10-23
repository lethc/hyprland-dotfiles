pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
    id: menu

    // Row awaiting a confirmatory second click; reset whenever the menu closes.
    property string armed: ""
    required property var barWindow
    property real positionX: 0

    // Fully native: no external scripts. The first click arms a row, the
    // second click on the same row executes it.
    function run(option) {
        if (menu.armed !== option) {
            menu.armed = option;
            return;
        }
        menu.armed = "";
        visible = false;
        if (option === "--logout")
            Language.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"]);
        else if (option === "--reboot")
            Language.execDetached(["systemctl", "reboot"]);
        else if (option === "--shutdown")
            Language.execDetached(["systemctl", "poweroff"]);
    }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 6 // Top bar: open below the bar.
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: 88
    implicitWidth: 220
    visible: false

    onVisibleChanged: {
        if (!visible)
            armed = "";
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
                        text: Language.t("Cerrar sesión"),
                        icon: "logout",
                        option: "--logout"
                    },
                    {
                        text: Language.t("Reiniciar"),
                        icon: "restart_alt",
                        option: "--reboot"
                    },
                    {
                        text: Language.t("Apagar"),
                        icon: "power_settings_new",
                        option: "--shutdown"
                    }
                ]

                Rectangle {
                    readonly property bool armed: menu.armed === modelData.option
                    required property var modelData

                    color: armed ? Theme.accent : mouse.pressed ? Theme.pressed : mouse.containsMouse ? Theme.accent : "transparent"
                    height: 24
                    radius: 5
                    width: 168

                    Behavior on color {
                        ColorAnimation {
                            duration: mouse.pressed && !armed ? 0 : 100
                        }
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        x: 10

                        Text {
                            color: parent.parent.armed || mouse.containsMouse ? Theme.onAccent : Theme.accent
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            text: parent.parent.modelData.icon
                        }
                        Text {
                            color: parent.parent.armed || mouse.containsMouse ? Theme.onAccent : Theme.text
                            font.family: "Google Sans Flex"
                            font.pixelSize: 12
                            text: parent.parent.armed ? Language.t("¿Confirmar ") + parent.parent.modelData.text.toLowerCase() + "?" : parent.parent.modelData.text
                        }
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: menu.run(parent.modelData.option)
                    }
                }
            }
        }
    }
}
