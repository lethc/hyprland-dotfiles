pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../panels"

// A transparent, full-height rail with two tabs, notifications and calendar, each
// using all of it. Only the header, cards and calendar paint a surface; the unused part of the screen stays visible and outside the mask.
AnimatedPopup {
    id: center

    required property var barWindow
    property var expandedKeys: []
    required property var hub
    // "notifications" or "calendar".
    property string tab: "notifications"
    readonly property bool listing: tab === "notifications"
    readonly property int headerHeight: listing ? 86 : 50
    readonly property int sectionGap: 12

    function toggleGroup(key) {
        expandedKeys = expandedKeys.includes(key) ? expandedKeys.filter(value => value !== key) : expandedKeys.concat([key]);
    }

    anchor.rect.x: Math.max(0, barWindow.width - implicitWidth - 12)
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 12)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.max(1, barWindow.screen.height - barWindow.height - 24)
    implicitWidth: Math.min(420, barWindow.screen.width - 24)
    visible: false
    mask: Region {
        item: header
        Region { item: center.listing ? notificationHit : null }
        Region { item: center.listing ? dateBar : null }
        Region { item: center.listing ? null : calendar }
    }


    onVisibleChanged: {
        if (!visible)
            tab = "notifications";
        else {
            hub.toastIds = [];
            hub.now = Date.now();
        }
    }

    Connections {
        target: center.hub
        function onGroupsChanged() {
            const keys = center.hub.groups.map(group => group.key);
            center.expandedKeys = center.expandedKeys.filter(key => keys.includes(key));
        }
    }
    BarReveal {
        shown: center.visible
        target: center.contentItem
    }
    GlassSurface {
        id: header
        Keys.onEscapePressed: center.visible = false
        width: parent.width
        height: center.headerHeight
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 18)
        border.width: 0

        Row {
            x: 12
            y: 10
            spacing: 6
            Repeater {
                model: ["notifications", "calendar"]
                ChoiceChip {
                    required property string modelData
                    objectName: "date-center-tab-" + modelData
                    width: (header.width - 24 - 28 - 12) / 2
                    text: modelData === "notifications" ? Language.t("Notificaciones · ") + center.hub.history.length : Language.t("Calendario")
                    chosen: center.tab === modelData
                    onClicked: center.tab = modelData
                }
            }
        }
        ChoiceChip {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 10
            width: 28
            text: "×"
            onClicked: center.visible = false
        }
        Row {
            x: 12
            y: 48
            width: parent.width - 24
            spacing: 8
            visible: center.listing
            ChoiceChip {
                width: (parent.width - parent.spacing) * 0.60
                text: center.hub.quiet ? Language.t("No molestar: activado") : Language.t("No molestar: desactivado")
                chosen: center.hub.quiet
                onClicked: {
                    center.hub.quiet = !center.hub.quiet;
                    if (center.hub.quiet) center.hub.toastIds = [];
                }
            }
            ChoiceChip {
                width: (parent.width - parent.spacing) * 0.40
                text: Language.t("Borrar todo")
                enabled: center.hub.history.length > 0
                onClicked: clearAll.start()
            }
        }
    }
    ListView {
        id: notificationList
        objectName: "notification-history-list"
        x: 0
        y: center.headerHeight + center.sectionGap
        width: parent.width
        height: Math.max(40, dateBar.y - center.sectionGap - y)
        visible: center.listing
        clip: true
        spacing: 8
        model: center.hub.groups
        boundsBehavior: Flickable.StopAtBounds
        transform: Translate {
            id: listDrift
        }
        ScrollBar.vertical: ScrollBar {
            id: notificationScroll
            width: 5
            hoverEnabled: true
            interactive: true
            minimumSize: 0.08
            policy: ScrollBar.AsNeeded
            background: Item {}
            contentItem: Rectangle {
                implicitWidth: 4
                radius: DesktopStyle.i3 ? 0 : 2
                color: notificationScroll.pressed || notificationScroll.hovered ? Theme.muted : Appearance.hairline
                opacity: notificationScroll.active || notificationScroll.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
        }
        delegate: NotificationGroup {
            required property var modelData
            width: ListView.view.width - (notificationScroll.visible ? 10 : 0)
            expanded: center.expandedKeys.includes(modelData.key)
            group: modelData
            hub: center.hub
            onToggleRequested: center.toggleGroup(modelData.key)
        }
    }
    // "Borrar todo" sweeps the whole list away before clearing the history.
    SequentialAnimation {
        id: clearAll
        ParallelAnimation {
            NumberAnimation {
                target: listDrift
                property: "x"
                to: 48
                duration: 200
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: notificationList
                property: "opacity"
                to: 0
                duration: 200
            }
        }
        ScriptAction {
            script: {
                center.hub.clear();
                listDrift.x = 0;
                notificationList.opacity = 1;
            }
        }
    }
    GlassSurface {
        x: 0
        y: center.headerHeight + center.sectionGap
        width: parent.width
        height: Math.min(80, notificationList.height)
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 16)
        border.width: 0
        visible: center.listing && center.hub.history.length === 0
        Text {
            anchors.centerIn: parent
            text: Language.t("No hay notificaciones")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 14
        }
    }
    Item {
        id: notificationHit
        y: notificationList.y
        width: center.width
        height: center.hub.history.length ? Math.min(notificationList.height, notificationList.contentHeight) : Math.min(80, notificationList.height)
    }
    // Today at a glance below the list, and a second way into the calendar.
    GlassSurface {
        id: dateBar
        objectName: "date-center-today"
        visible: center.listing
        width: parent.width
        height: 40
        y: parent.height - height
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 16)
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: Language.tr("Abrir el calendario", "Open the calendar")
        Keys.onReturnPressed: center.tab = "calendar"
        Keys.onSpacePressed: center.tab = "calendar"
        Keys.onEscapePressed: center.visible = false
        Text {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 60
            elide: Text.ElideRight
            text: calendar.stamp
            color: dateMouse.containsMouse ? Theme.accent : Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: "calendar_month"
            color: dateMouse.containsMouse ? Theme.accent : Theme.muted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 20
        }
        MouseArea {
            id: dateMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: center.tab = "calendar"
        }
    }
    CalendarContent {
        id: calendar
        objectName: "date-center-calendar"
        visible: !center.listing
        fill: true
        title: stamp
        showClose: false
        y: center.headerHeight + center.sectionGap
        width: parent.width
        height: parent.height - y
        onCloseRequested: center.visible = false
    }
}
