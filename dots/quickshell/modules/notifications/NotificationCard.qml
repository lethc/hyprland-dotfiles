pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"
import "RelativeTime.js" as RelativeTime
import "NotificationIcons.js" as Icons

Rectangle {
    id: card
    readonly property string appIconSource: {
        if (Icons.imageIsIcon(notification) && notification.image)
            return Theme.themedIcon(notification.image);
        let icon = Icons.iconName(notification);
        if (!icon && notification.desktopEntry)
            icon = DesktopEntries.heuristicLookup(notification.desktopEntry)?.icon || "";
        return Icons.resolvedSource(Theme.themedIcon(icon), (name, fallback) => Quickshell.iconPath(name, fallback));
    }
    property bool embedded: false
    property bool expanded: false
    property int groupCount: 0
    property var hub: null
    required property var notification
    property real receivedAt: notification.timestamp || 0
    property real now: hub?.now ?? Date.now()

    border.width: 0
    color: embedded ? "transparent" : Appearance.notification
    implicitHeight: Math.max(40, content.implicitHeight) + 24
    radius: DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 10 : 18
    SurfaceEdge {
        anchors.fill: parent
        radius: card.radius
        strength: DesktopStyle.kali ? .4 : 1
        visible: !card.embedded
    }
    HoverHandler {
        id: cardHover
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Appearance.hover
        opacity: !card.embedded && cardHover.hovered ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 120
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !card.embedded
        cursorShape: Qt.PointingHandCursor
        onClicked: card.expanded = !card.expanded
    }
    Image {
        id: originIcon
        x: 12
        y: 14
        width: 40
        height: 40
        source: card.appIconSource
        smooth: true
        mipmap: true
        sourceSize.width: 240
        sourceSize.height: 200
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
    }
    Text {
        x: 17
        y: 18
        width: 30
        height: 32
        visible: !originIcon.visible
        text: "notifications"
        color: Theme.accent
        font.family: "Material Symbols Rounded"
        font.pixelSize: 30
    }
    Rectangle {
        x: 36
        y: 7
        width: Math.max(18, badge.implicitWidth + 8)
        height: 18
        radius: DesktopStyle.kali ? 4 : 9
        visible: card.groupCount > 1
        color: Theme.surface
        Text {
            id: badge
            anchors.centerIn: parent
            text: card.groupCount
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 10
            font.bold: true
        }
    }
    Column {
        id: content
        x: 64
        y: 12
        width: parent.width - 76
        spacing: 4
        Row {
            spacing: 6
            width: parent.width
            height: 20
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - age.width - 20 - 12)
                text: card.notification.appName || Language.t("Notificación")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.text
                font.family: "Google Sans Flex"
                font.pixelSize: 12
                font.bold: true
            }
            Text {
                id: age
                anchors.verticalCenter: parent.verticalCenter
                text: RelativeTime.label(card.receivedAt, card.now, Language.english)
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 10
            }
            Rectangle {
                width: 20
                height: 20
                radius: DesktopStyle.kali ? 4 : 7
                color: dismissMouse.containsMouse ? Appearance.hover : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "close"
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 14
                }
                MouseArea {
                    id: dismissMouse
                    objectName: "notification-dismiss"
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (card.hub)
                            card.hub.dismissRecord(card.notification);
                        else
                            card.notification.dismiss();
                    }
                }
            }
        }
        Row {
            spacing: 8
            width: parent.width
            Column {
                spacing: 3
                width: parent.width - (preview.visible ? preview.width + 8 : 0)
                Text {
                    width: parent.width
                    text: card.notification.summary
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: card.expanded ? 3 : 1
                    color: Theme.text
                    font.family: "Google Sans Flex"
                    font.pixelSize: 13
                    font.bold: true
                }
                Text {
                    width: parent.width
                    text: card.notification.body
                    visible: text.length > 0 && text !== card.notification.summary
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: card.expanded ? 8 : 2
                    color: Theme.text
                    font.family: "Google Sans Flex"
                    font.pixelSize: 12
                }
            }
            Image {
                id: preview
                source: Icons.imageIsIcon(card.notification) ? "" : card.notification.image || ""
                asynchronous: true
                smooth: true
                fillMode: Image.PreserveAspectFit
                sourceSize.height: 200
                sourceSize.width: 240
                width: 58
                height: 48
                visible: status === Image.Ready
            }
        }
        Flow {
            spacing: 5
            width: parent.width
            visible: (card.notification.actions?.length || 0) > 0
            Repeater {
                model: card.notification.actions || []
                Rectangle {
                    required property var modelData
                    color: actionMouse.containsMouse ? (DesktopStyle.kali ? Theme.accent : Appearance.selection) : Appearance.control
                    height: 24
                    radius: DesktopStyle.kali ? 4 : 8
                    border.width: DesktopStyle.kali ? 1 : 0
                    border.color: DesktopStyle.kali ? Theme.border : "transparent"
                    SurfaceEdge {
                        anchors.fill: parent
                        radius: parent.radius
                        strength: .5
                        visible: !DesktopStyle.kali
                    }
                    width: Math.min(actionText.implicitWidth + 16, content.width)
                    Text {
                        id: actionText
                        anchors.centerIn: parent
                        width: parent.width - 16
                        text: parent.modelData.text
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: actionMouse.containsMouse ? (DesktopStyle.kali ? Appearance.menuAccentInk : Theme.accent) : Theme.text
                        font.family: "Google Sans Flex"
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: actionMouse
                        objectName: "notification-action"
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: parent.modelData.invoke()
                    }
                }
            }
        }
    }
}
