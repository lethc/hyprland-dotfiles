pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

Item {
    id: groupCard

    property bool expanded: false
    required property var group
    required property var hub
    readonly property bool multiple: group.items.length > 1
    readonly property bool collapsed: multiple && !expanded
    signal toggleRequested

    // Expanding and collapsing animate the height; the clip reveals or hides
    // the cards while the groups below follow. Creation does not animate:
    // the list rebuilds its delegates whenever the history changes.
    property bool animateHeight: false
    property real shownHeight: content.implicitHeight + (collapsed ? 12 : 0)
    property real expandedAt: 0
    property bool leaving: false
    onExpandedChanged: expandedAt = Date.now()
    Component.onCompleted: Qt.callLater(() => groupCard.animateHeight = true)
    Behavior on shownHeight {
        enabled: groupCard.animateHeight && !groupCard.leaving
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }
    implicitHeight: shownHeight
    clip: true

    // Clearing the group slides it away, closes its gap, then removes it.
    function dismiss() {
        if (leaving)
            return;
        leaving = true;
        leave.start();
    }
    transform: Translate {
        id: drift
    }
    SequentialAnimation {
        id: leave
        ParallelAnimation {
            NumberAnimation {
                target: drift
                property: "x"
                to: groupCard.width * .35
                duration: 170
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: groupCard
                property: "opacity"
                to: 0
                duration: 170
            }
        }
        NumberAnimation {
            target: groupCard
            property: "shownHeight"
            to: 0
            duration: 150
            easing.type: Easing.InOutCubic
        }
        ScriptAction {
            script: groupCard.hub.dismissGroup(groupCard.group.items)
        }
    }
    HoverHandler {
        id: groupHover
    }

    // Paint only the exposed bottoms, so translucent layers do not darken
    // the whole front card or cover its text.
    Item {
        y: content.implicitHeight
        width: parent.width
        height: 12
        visible: groupCard.collapsed
        clip: true
        Rectangle {
            x: 12
            y: -content.implicitHeight + 12
            width: parent.width - 24
            height: content.implicitHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 10 : 18)
            color: Appearance.notification
            opacity: .70
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                strength: DesktopStyle.kali ? .4 : .7
            }
        }
        Rectangle {
            x: 6
            y: -content.implicitHeight + 6
            width: parent.width - 12
            height: content.implicitHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 10 : 18)
            color: Appearance.notification
            opacity: .85
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                strength: .85
            }
        }
    }
    Rectangle {
        id: front
        width: parent.width
        height: content.implicitHeight
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : DesktopStyle.deepin ? 10 : 18)
        color: Appearance.notification
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            sheen: 1
        }
        visible: groupCard.collapsed
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Appearance.hover
            opacity: groupHover.hovered ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: 120
                }
            }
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
            height: visible ? (groupCard.expanded ? 30 : 22) : 0
            visible: groupCard.multiple
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 12)
            color: groupCard.expanded ? Appearance.panel : "transparent"
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                visible: groupCard.expanded
                strength: DesktopStyle.kali ? .4 : .7
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Appearance.hover
                opacity: groupCard.expanded && headerMouse.containsMouse ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                    }
                }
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
                text: groupCard.expanded ? groupCard.group.name + " · " + groupCard.group.items.length + " · " + Language.t("Contraer grupo") : Language.t("Mostrar ") + (groupCard.group.items.length - 1) + " " + (groupCard.group.items.length === 2 ? Language.t("notificación más") : Language.t("notificaciones más"))
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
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
                y: 1
                width: 20
                height: 20
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 9)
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
                    onClicked: groupCard.dismiss()
                }
            }
        }
        Repeater {
            model: groupCard.expanded ? groupCard.group.items : groupCard.group.items.slice(0, 1)
            NotificationCard {
                required property var modelData
                required property int index
                width: content.width
                Component.onCompleted: if (groupCard.expanded && index > 0 && Date.now() - groupCard.expandedAt < 150)
                    enter((index - 1) * 35)
                embedded: groupCard.collapsed
                expanded: groupCard.expanded
                groupCount: groupCard.collapsed ? groupCard.group.items.length : 0
                hub: groupCard.hub
                notification: modelData
            }
        }
    }
}
