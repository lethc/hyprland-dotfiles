pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"

PanelWindow {
    id: menu
    required property var barWindow
    property string armed: ""

    // A second click confirms the selected action; no command runs on opening.
    function run(option) {
        if (!["--logout", "--reboot", "--shutdown"].includes(option))
            return;
        if (armed !== option) {
            armed = option;
            return;
        }
        armed = "";
        visible = false;
        if (option === "--logout")
            Language.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"]);
        else
            Language.execDetached(["systemctl", option === "--reboot" ? "reboot" : "poweroff"]);
    }
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-power"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    visible: false
    onVisibleChanged: armed = ""

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: menu.visible = false
        MouseArea {
            anchors.fill: parent
            onClicked: menu.visible = false
        }
        GlassSurface {
            anchors.centerIn: parent
            width: Math.min(520, menu.width - 48)
            height: content.implicitHeight + 48
            radius: Appearance.panelRadius
            MouseArea { anchors.fill: parent }
            Column {
                id: content
                x: 24; y: 24
                width: parent.width - 48
                spacing: 20
                Text {
                    text: Language.tr("Sesión y energía", "Session and power")
                    color: Theme.text
                    font.family: "Google Sans Flex"
                    font.pixelSize: 22
                    font.bold: true
                }
                Text {
                    width: parent.width
                    text: menu.armed ? Language.tr("Pulsa de nuevo para confirmar la acción.", "Click again to confirm the action.") : Language.tr("¿Qué quieres hacer?", "What would you like to do?")
                    color: Theme.muted
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: [
                            {text: Language.t("Cerrar sesión"), icon: "logout", option: "--logout"},
                            {text: Language.t("Reiniciar"), icon: "restart_alt", option: "--reboot"},
                            {text: Language.t("Apagar"), icon: "power_settings_new", option: "--shutdown"}
                        ]
                        Rectangle {
                            id: action
                            required property var modelData
                            readonly property bool armed: menu.armed === modelData.option
                            width: (content.width - 16) / 3
                            height: 124
                            radius: 16
                            color: armed ? Appearance.selection : mouse.pressed ? Appearance.pressed : mouse.containsMouse ? Appearance.hover : Appearance.control
                            SurfaceEdge { anchors.fill: parent; radius: action.radius }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 22
                                text: action.modelData.icon
                                color: action.armed ? Theme.accent : Theme.text
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 36
                            }
                            Text {
                                x: 8; y: 78
                                width: parent.width - 16
                                text: action.modelData.text
                                color: Theme.text
                                font.family: "Google Sans Flex"
                                font.pixelSize: 13
                                font.bold: action.armed
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: menu.run(action.modelData.option)
                            }
                        }
                    }
                }
                ChoiceChip {
                    width: parent.width
                    text: Language.tr("Cancelar · Esc", "Cancel · Esc")
                    onClicked: menu.visible = false
                }
            }
        }
    }
}
