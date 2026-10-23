pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"

PopupWindow {
    id: center

    required property var barWindow
    property var expandedKeys: []
    required property var hub

    function toggleGroup(key) {
        expandedKeys = expandedKeys.includes(key) ? expandedKeys.filter(value => value !== key) : expandedKeys.concat([key]);
    }

    anchor.rect.x: Math.max(0, barWindow.width - implicitWidth - 12)
    anchor.rect.y: barWindow.height + 6 // Top bar: open below the bar.
    anchor.window: barWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: Math.min(560, barWindow.screen.height - 80)
    implicitWidth: 420
    visible: false

    onVisibleChanged: {
        if (visible)
            hub.toastIds = [];
    }

    Connections {
        function onGroupsChanged() {
            const keys = center.hub.groups.map(group => group.key);
            center.expandedKeys = center.expandedKeys.filter(key => keys.includes(key));
        }

        target: center.hub
    }
    GlassSurface {
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        radius: 12

        Text {
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 17
            font.weight: Font.DemiBold
            text: Language.t("Notificaciones · ") + center.hub.history.length
            x: 18
            y: 18
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 12
            color: closeMouse.pressed ? Appearance.pressed : closeMouse.containsMouse ? Appearance.hover : "transparent"
            height: 28
            radius: 6
            width: 28
            y: 12

            Behavior on color {
                ColorAnimation {
                    duration: closeMouse.pressed ? 0 : 120
                }
            }

            Text {
                anchors.centerIn: parent
                color: Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                text: "close"
            }
            MouseArea {
                id: closeMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true

                onClicked: center.visible = false
            }
        }
        Row {
            spacing: 8
            x: 18
            y: 52

            Repeater {
                model: [center.hub.quiet ? "No molestar: activado" : "No molestar: desactivado", "Borrar todo"]

                Rectangle {
                    required property int index
                    required property string modelData

                    color: controlMouse.pressed ? Appearance.pressed : controlMouse.containsMouse ? Appearance.hover : Appearance.control
                    height: 28
                    radius: 6
                    width: index === 0 ? 224 : 150

                    Behavior on color {
                        ColorAnimation {
                            duration: controlMouse.pressed ? 0 : 120
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        color: parent.index === 0 && center.hub.quiet ? Theme.accent : Theme.text
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                        text: parent.modelData
                    }
                    MouseArea {
                        id: controlMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: {
                            if (parent.index === 0) {
                                center.hub.quiet = !center.hub.quiet;
                                if (center.hub.quiet)
                                    center.hub.toastIds = [];
                            } else
                                center.hub.clear();
                        }
                    }
                }
            }
        }
        ListView {
            id: notificationList

            clip: true
            model: center.hub.groups
            spacing: 12

            ScrollBar.vertical: ScrollBar {
                id: notificationScroll

                hoverEnabled: true
                interactive: true
                minimumSize: 0.08
                policy: notificationList.contentHeight > notificationList.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 8

                background: Rectangle {
                    color: Appearance.control
                    radius: 4
                }
                contentItem: Rectangle {
                    color: notificationScroll.pressed ? Theme.muted : notificationScroll.hovered ? Theme.muted : Appearance.hairline
                    implicitWidth: 6
                    radius: 3

                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }
                }
            }
            delegate: NotificationGroup {
                required property var modelData

                expanded: center.expandedKeys.includes(modelData.key)
                group: modelData
                hub: center.hub
                width: ListView.view.width - (notificationScroll.visible ? 14 : 0)

                onToggleRequested: center.toggleGroup(modelData.key)
            }

            anchors {
                bottom: parent.bottom
                bottomMargin: 18
                left: parent.left
                leftMargin: 18
                right: parent.right
                rightMargin: 18
                top: parent.top
                topMargin: 94
            }
        }
        Text {
            anchors.centerIn: parent
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 18
            text: Language.t("No hay notificaciones")
            visible: center.hub.history.length === 0
        }
    }
}
