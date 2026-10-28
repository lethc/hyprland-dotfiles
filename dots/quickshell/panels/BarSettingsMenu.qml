pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
    id: menu
    required property var barWindow
    property real positionX: 8
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 6
    implicitWidth: 280
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    grabFocus: true
    visible: false
    GlassSurface {
        anchors.fill: parent
        radius: 12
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
                text: Language.t(BarLayout.unlocked ? "Barra superior · edición" : "Barra superior · bloqueada")
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 11
            }
            Repeater {
                model: [
                    {
                        icon: BarLayout.unlocked ? "lock" : "drag_indicator",
                        name: Language.t(BarLayout.unlocked ? "Bloquear posición de los elementos" : "Permitir mover los elementos"),
                        action: "lock"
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
                    radius: 4
                    color: mouse.containsMouse ? Appearance.hover : "transparent"
                    opacity: BarLayout.ready ? 1 : 0.5
                    Text {
                        x: 7
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.icon
                        color: Theme.text
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16
                    }
                    Text {
                        x: 30
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.name
                        color: Theme.text
                        font.family: "Google Sans Flex"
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
                                if (action === "lock")
                                    BarLayout.setUnlocked(!BarLayout.unlocked);
                                else
                                    BarLayout.resetOrder();
                            });
                        }
                    }
                }
            }
            Text {
                width: parent.width - 12
                x: 6
                visible: !!BarLayout.error
                text: BarLayout.error
                color: Theme.red
                font.family: "Google Sans Flex"
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
