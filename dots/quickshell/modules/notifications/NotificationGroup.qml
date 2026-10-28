pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

Item {
    id: groupCard

    property bool expanded: false
    required property var group
    required property var hub
    readonly property bool multiple: group.items.length > 1
    readonly property bool collapsed: multiple && !expanded
    signal toggleRequested

    implicitHeight: content.implicitHeight + (collapsed ? 8 : 0)
    HoverHandler { id: groupHover }

    Rectangle {
        color: Theme.alpha(Theme.surface, 0.40)
        height: content.implicitHeight
        radius: 16
        visible: groupCard.collapsed
        width: parent.width - 16
        x: 8
        y: 8
    }
    Rectangle {
        color: Theme.alpha(Theme.surface, 0.56)
        height: content.implicitHeight
        radius: 16
        visible: groupCard.collapsed
        width: parent.width - 8
        x: 4
        y: 4
    }
    Rectangle {
        id: front
        width: parent.width
        height: content.implicitHeight
        radius: 16
        color: Appearance.panel
        visible: groupCard.collapsed
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Appearance.hover
            opacity: groupHover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        // One target and one hover surface for the entire collapsed stack.
        // Actual notification actions/dismiss buttons above it keep their input.
        MouseArea {
            objectName: "notification-group-toggle"
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: groupCard.toggleRequested()
        }
    }
    Column {
        id: content
        width: parent.width
        spacing: groupCard.expanded ? 8 : 0

        Rectangle {
            id: groupHeader
            objectName: "notification-group-header"
            width: parent.width
            height: visible ? 36 : 0
            visible: groupCard.multiple
            radius: 12
            color: groupCard.expanded ? Appearance.panel : "transparent"
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Appearance.hover
                opacity: groupCard.expanded && headerMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
            MouseArea {
                id: headerMouse
                anchors.fill: parent
                enabled: groupCard.expanded
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: groupCard.toggleRequested()
            }
            Text {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 86
                text: groupCard.expanded ? groupCard.group.name + " · " + groupCard.group.items.length + " · " + Language.t("Contraer grupo")
                    : Language.t("Mostrar ") + (groupCard.group.items.length - 1) + " " + (groupCard.group.items.length === 2 ? Language.t("notificación más") : Language.t("notificaciones más"))
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                x: parent.width - 66
                anchors.verticalCenter: parent.verticalCenter
                text: groupCard.expanded ? "expand_less" : "expand_more"
                color: Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
            }
            Rectangle {
                x: parent.width - 36
                y: 4
                width: 28
                height: 28
                radius: 9
                color: clearMouse.pressed ? Appearance.pressed : clearMouse.containsMouse ? Appearance.hover : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "delete_sweep"
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 18
                }
                MouseArea {
                    id: clearMouse
                    objectName: "notification-group-dismiss"
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: groupCard.hub.dismissGroup(groupCard.group.items)
                }
            }
        }
        Repeater {
            model: groupCard.expanded ? groupCard.group.items : groupCard.group.items.slice(0, 1)
            NotificationCard {
                required property var modelData
                width: content.width
                embedded: groupCard.collapsed
                hub: groupCard.hub
                notification: modelData
            }
        }
    }
}
