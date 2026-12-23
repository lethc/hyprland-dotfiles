pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"

// Right-click menu of a window in «Ventanas y espacios». It lives inside the
// switcher's own layer: a second Wayland grab would take the keyboard from it.
Item {
    id: menu
    required property var controller
    property var windowData: null
    readonly property bool opened: windowData !== null
    readonly property alias surface: surface

    function open(window, point) {
        surface.positionX = point.x;
        surface.positionY = point.y;
        windowData = window;
    }
    function close() {
        windowData = null;
    }

    anchors.fill: parent
    visible: opened

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: event => {
            menu.close();
            // A right click on another window opens its menu directly.
            event.accepted = event.button !== Qt.RightButton;
        }
        onWheel: event => {
            menu.close();
            event.accepted = false;
        }
    }
    MenuSurface {
        id: surface
        property real positionX: 0
        property real positionY: 0
        x: Math.max(8, Math.min(positionX, menu.width - width - 8))
        y: Math.max(8, Math.min(positionY, menu.height - height - 8))
        width: 190
        height: content.implicitHeight + 12
        // Nothing blurs what is under it within the same layer: keep it solid.
        color: Theme.alpha(Appearance.panel, .98)
        gradient: null
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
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
                rightPadding: 8
                text: menu.windowData ? menu.controller.appName(menu.windowData) : ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                color: Appearance.uiMuted
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            Repeater {
                model: [
                    {
                        label: Language.t("Abrir"),
                        icon: "open_in_new",
                        run: window => menu.controller.activate(window)
                    },
                    {
                        label: Language.t("Cerrar ventana"),
                        icon: "close",
                        run: window => menu.controller.closeWindow(window)
                    }
                ]
                Rectangle {
                    id: option
                    required property var modelData
                    objectName: "option-" + modelData.icon
                    width: content.width
                    height: 28
                    radius: DesktopStyle.i3 ? 0 : 6
                    color: mouse.containsMouse ? Theme.accent : "transparent"
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: modelData.label
                    Text {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData.icon
                        color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.accent)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                    }
                    Text {
                        x: 34
                        width: parent.width - 42
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData.label
                        elide: Text.ElideRight
                        color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const window = menu.windowData;
                            menu.close();
                            option.modelData.run(window);
                        }
                    }
                }
            }
        }
    }
}
