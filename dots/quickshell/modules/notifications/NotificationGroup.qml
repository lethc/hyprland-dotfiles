pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

Item {
    id: groupCard

    property bool expanded: false
    required property var group
    required property var hub
    readonly property bool multiple: group.items.length > 1

    signal toggleRequested

    implicitHeight: front.implicitHeight + (multiple && !expanded ? 12 : 0)

    Rectangle {
        border.width: 0
        color: Appearance.card
        height: front.height
        radius: 12
        visible: groupCard.multiple && !groupCard.expanded
        width: parent.width - 16
        x: 8
        y: 12
    }
    Rectangle {
        border.width: 0
        color: Appearance.card
        height: front.height
        radius: 12
        visible: groupCard.multiple && !groupCard.expanded
        width: parent.width - 8
        x: 4
        y: 6
    }
    Rectangle {
        id: front

        border.color: Appearance.hairline
        color: Appearance.card
        implicitHeight: content.implicitHeight
        radius: 12
        width: parent.width

        Column {
            id: content

            width: parent.width

            Item {
                height: visible ? 32 : 0
                visible: groupCard.multiple && groupCard.expanded
                width: parent.width

                Text {
                    color: Theme.muted
                    elide: Text.ElideRight
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                    text: groupCard.group.name + " · " + groupCard.group.items.length
                    textFormat: Text.PlainText

                    anchors {
                        left: parent.left
                        leftMargin: 12
                        right: parent.right
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                }
            }
            Item {
                height: visible ? 36 : 0
                visible: groupCard.multiple
                width: parent.width

                Rectangle {
                    color: expandMouse.pressed ? Appearance.pressed : expandMouse.containsMouse ? Appearance.hover : "transparent"
                    height: 28
                    radius: 14
                    width: parent.width - 44
                    x: 6
                    y: 4

                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }

                    Text {
                        color: Theme.muted
                        elide: Text.ElideRight
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                        text: groupCard.expanded ? Language.t("Contraer grupo") : "Mostrar " + (groupCard.group.items.length - 1) + " " + (groupCard.group.items.length === 2 ? Language.t("notificación más") : Language.t("notificaciones más"))

                        anchors {
                            left: parent.left
                            leftMargin: 8
                            right: expandIcon.left
                            rightMargin: 4
                            verticalCenter: parent.verticalCenter
                        }
                    }
                    Text {
                        id: expandIcon

                        color: Theme.muted
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        text: groupCard.expanded ? "expand_less" : "expand_more"

                        anchors {
                            right: parent.right
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        id: expandMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: groupCard.toggleRequested()
                    }
                }
                Rectangle {
                    color: clearMouse.pressed ? Appearance.pressed : clearMouse.containsMouse ? Appearance.hover : "transparent"
                    height: 28
                    radius: 14
                    width: 28
                    y: 4

                    Behavior on color {
                        ColorAnimation {
                            duration: 120
                        }
                    }

                    anchors {
                        right: parent.right
                        rightMargin: 6
                    }
                    Text {
                        anchors.centerIn: parent
                        color: Theme.muted
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18
                        text: "delete_sweep"
                    }
                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: groupCard.hub.dismissGroup(groupCard.group.items)
                    }
                }
            }
            Column {
                spacing: groupCard.expanded ? 8 : 0
                width: parent.width

                Repeater {
                    model: groupCard.expanded ? groupCard.group.items : groupCard.group.items.slice(0, 1)

                    NotificationCard {
                        required property var modelData

                        embedded: true
                        hub: groupCard.hub
                        notification: modelData
                        width: content.width
                    }
                }
            }
        }
    }
}
