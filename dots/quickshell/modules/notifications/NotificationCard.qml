pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"

Rectangle {
    id: card

    // Originating app icon: theme names are resolved to file paths, plain
    // paths pass through, missing icons collapse to "".
    readonly property string appIconSource: {
        const icon = card.notification.appIcon;
        if (!icon || icon.length === 0)
            return "";
        if (icon.startsWith("/") || icon.startsWith("file://"))
            return icon;
        return Quickshell.iconPath(icon, "");
    }
    property bool embedded: false
    property var hub: null // Set for history records; toasts still use live Notifications.
    required property var notification

    border.width: 0
    // Collapsed stacks own the material; expanded rows and toasts paint a card.
    color: embedded ? "transparent" : Appearance.panel
    implicitHeight: content.implicitHeight + 32
    radius: 16

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Appearance.hover
        opacity: !card.embedded && cardHover.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    HoverHandler {
        id: cardHover
    }
    Column {
        id: content

        spacing: 8

        anchors {
            left: parent.left
            margins: 16
            right: parent.right
            top: parent.top
        }
        Row {
            spacing: 6
            width: parent.width

            Image {
                id: originIcon

                anchors.verticalCenter: parent.verticalCenter
                fillMode: Image.PreserveAspectFit
                height: 16
                source: card.appIconSource
                visible: card.appIconSource.length > 0 && originIcon.status !== Image.Error
                width: 16
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                elide: Text.ElideRight
                font.family: "Google Sans Flex"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                text: card.notification.appName || Language.t("Notificación")
                textFormat: Text.PlainText
                width: parent.width - 34 - (originIcon.visible ? 22 : 0)
            }
            Rectangle {
                color: dismissMouse.pressed ? Appearance.pressed : dismissMouse.containsMouse ? Appearance.hover : "transparent"
                height: 24
                radius: 8
                width: 28

                Behavior on color {
                    ColorAnimation {
                        duration: dismissMouse.pressed ? 0 : 120
                    }
                }

                Text {
                    anchors.centerIn: parent
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 16
                    text: "close"
                }
                MouseArea {
                    id: dismissMouse
                    objectName: "notification-dismiss"

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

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
            spacing: 12
            width: parent.width

            Column {
                spacing: 6
                width: parent.width - (preview.visible ? preview.width + 12 : 0)

                Text {
                    color: Theme.text
                    font.bold: true
                    font.family: "Google Sans Flex"
                    font.pixelSize: 14
                    text: card.notification.summary
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                }
                Text {
                    color: Theme.muted
                    elide: Text.ElideRight
                    font.family: "Google Sans Flex"
                    font.pixelSize: 13
                    maximumLineCount: 8
                    text: card.notification.body
                    textFormat: Text.PlainText
                    visible: text.length > 0
                    width: parent.width
                    wrapMode: Text.Wrap
                }
            }
            Image {
                id: preview

                asynchronous: true
                fillMode: Image.PreserveAspectFit
                height: 64
                smooth: true
                // Quickshell resolves notification image-data and image-path hints.
                source: card.notification.image || ""
                sourceSize.height: 252
                sourceSize.width: 300
                visible: status === Image.Ready
                width: 76
            }
        }
        Flow {
            spacing: 6
            width: parent.width

            Repeater {
                model: card.notification.actions

                Rectangle {
                    required property var modelData

                    color: actionMouse.pressed ? Appearance.pressed : actionMouse.containsMouse ? Appearance.selection : Appearance.control
                    height: 28
                    radius: 8
                    width: Math.min(actionText.implicitWidth + 20, content.width)

                    Behavior on color {
                        ColorAnimation {
                            duration: actionMouse.pressed ? 0 : 120
                        }
                    }

                    Text {
                        id: actionText

                        anchors.centerIn: parent
                        color: actionMouse.containsMouse || actionMouse.pressed ? Theme.accent : Theme.text
                        elide: Text.ElideRight
                        font.family: "Google Sans Flex"
                        font.pixelSize: 12
                        text: parent.modelData.text
                        textFormat: Text.PlainText
                        width: parent.width - 20
                    }
                    MouseArea {
                        id: actionMouse
                        objectName: "notification-action"

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true

                        onClicked: parent.modelData.invoke()
                    }
                }
            }
        }
    }
}
