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
        shown = false;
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
    // `shown` is the logical state; the surface stays mapped, without keyboard
    // or input, while BarReveal plays the exit.
    property bool shown: false
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: shown || closeHold.running
    mask: Region {
        width: menu.shown ? menu.width : 0
        height: menu.shown ? menu.height : 0
    }
    Timer {
        id: closeHold
        interval: 180
    }
    onShownChanged: {
        armed = "";
        if (!shown) {
            closeHold.restart();
            return;
        }
        closeHold.stop();
        if (shown)
            Qt.callLater(() => {
                if (menu.shown)
                    actions.itemAt(0)?.forceActiveFocus(Qt.TabFocusReason);
            });
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: menu.shown = false
        MouseArea {
            anchors.fill: parent
            onClicked: menu.shown = false
        }
        GlassSurface {
            anchors.centerIn: parent
            BarReveal { shown: menu.shown }
            width: Math.min(520, menu.width - 48)
            height: content.implicitHeight + 48
            radius: Appearance.panelRadius
            MouseArea { anchors.fill: parent }
            Column {
                id: content
                x: 24; y: 24
                width: parent.width - 48
                spacing: 20
                // Which account is about to log out or power off.
                Row {
                    width: parent.width
                    spacing: 14
                    UserAvatar {
                        id: account
                        width: 48
                        height: 48
                        current: menu.shown
                    }
                    Column {
                        width: parent.width - account.width - 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            text: Language.tr("Sesión y energía", "Session and power")
                            elide: Text.ElideRight
                            color: Theme.text
                            font.family: Appearance.uiFont
                            font.pixelSize: 22
                            font.bold: true
                        }
                        Text {
                            width: parent.width
                            text: account.userName
                            elide: Text.ElideRight
                            color: Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                        }
                    }
                }
                Text {
                    width: parent.width
                    text: menu.armed ? Language.tr("Pulsa de nuevo para confirmar la acción.", "Click again to confirm the action.") : Language.tr("¿Qué quieres hacer?", "What would you like to do?")
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        id: actions
                        model: [
                            {text: Language.t("Cerrar sesión"), icon: "logout", option: "--logout"},
                            {text: Language.t("Reiniciar"), icon: "restart_alt", option: "--reboot"},
                            {text: Language.t("Apagar"), icon: "power_settings_new", option: "--shutdown"}
                        ]
                        Rectangle {
                            id: action
                            required property var modelData
                            required property int index
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.text
                            onActiveFocusChanged: if (activeFocus) menu.armed = ""
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                    // Tab cycles through the actions only, in both directions.
                                    event.accepted = true;
                                    const back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier);
                                    actions.itemAt((action.index + (back ? actions.count - 1 : 1)) % actions.count).forceActiveFocus(back ? Qt.BacktabFocusReason : Qt.TabFocusReason);
                                } else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key)) {
                                    event.accepted = true;
                                    if (!event.isAutoRepeat)
                                        menu.run(modelData.option);
                                }
                            }
                            readonly property bool armed: menu.armed === modelData.option
                            width: (content.width - 16) / 3
                            height: 124
                            radius: DesktopStyle.i3 ? 0 : 16
                            border.width: activeFocus ? 2 : 0
                            border.color: Theme.accent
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
                                font.family: Appearance.uiFont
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
                                onClicked: {
                                    action.forceActiveFocus(Qt.MouseFocusReason);
                                    menu.run(action.modelData.option);
                                }
                            }
                        }
                    }
                }
                Text {
                    width: parent.width
                    text: Language.tr("Presiona Esc para cancelar.", "Press Esc to cancel.")
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
