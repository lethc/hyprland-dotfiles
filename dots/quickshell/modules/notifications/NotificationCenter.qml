pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../panels"

// A transparent, full-height rail with two tabs, notifications and calendar, each
// using all of it. Only the cards, calendar and bottom bar paint a surface; the unused part of the screen stays visible and outside the mask.
AnimatedPopup {
    id: center

    required property var barWindow
    property var expandedKeys: []
    required property var hub
    readonly property string tab: hub.dateTab
    readonly property bool listing: tab === "notifications"
    readonly property int barHeight: 48
    readonly property int sectionGap: 12

    // The keybind's way in: the calendar with a new task for today.
    readonly property bool composing: visible && !listing && calendar.composing
    function compose() {
        hub.dateTab = "calendar";
        visible = true;
        calendar.selected = new Date();
        calendar.compose(new Date());
    }
    // The reminders' way in: the calendar on a view with today's list.
    function showTasks() {
        hub.dateTab = "calendar";
        visible = true;
        calendar.selected = new Date();
        if (calendar.view !== "Month")
            calendar.view = "Day";
    }
    onListingChanged: if (listing) calendar.closeSheet()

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
        item: bar
        Region { item: center.listing ? notificationHit : null }
        Region { item: center.listing ? null : calendar }
    }


    // TickTick is read every few minutes; showing the calendar asks again.
    readonly property bool planning: visible && !listing
    onPlanningChanged: if (planning) barWindow.ticktick?.refresh()

    onVisibleChanged: {
        if (visible) {
            hub.toastIds = [];
            hub.now = Date.now();
            // The calendar's day list opens on today, not on yesterday's choice.
            calendar.selected = new Date();
        } else {
            calendar.closeSheet();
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
    Shortcut {
        sequence: "Escape"
        enabled: center.visible
        // Escape steps out of the new-task sheet before closing the panel.
        onActivated: if (center.listing || !calendar.dismiss()) center.visible = false
    }
    ListView {
        id: notificationList
        objectName: "notification-history-list"
        x: 0
        y: 0
        width: parent.width
        height: Math.max(40, bar.y - center.sectionGap - y)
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
        y: 0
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
    // The two tabs, today's date doubling as the way into the calendar, and the
    // actions on the history kept apart at the far end.
    GlassSurface {
        id: bar
        objectName: "date-center-bar"
        width: parent.width
        height: center.barHeight
        y: parent.height - height
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : height / 2)
        border.width: 0
        MouseArea {
            anchors.fill: parent
        }
        Row {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            FooterChip {
                id: listTab
                objectName: "date-center-tab-notifications"
                fill: Appearance.control
                symbol: "notifications"
                chosen: center.listing
                Accessible.name: Language.t("Notificaciones · ") + center.hub.history.length
                onClicked: center.hub.dateTab = "notifications"
                Rectangle {
                    objectName: "date-center-count"
                    visible: center.hub.history.length > 0
                    x: parent.width - width / 2 - 5
                    y: -4
                    width: Math.max(height, count.implicitWidth + 8)
                    height: 16
                    radius: DesktopStyle.i3 ? 0 : height / 2
                    color: Theme.accent
                    Text {
                        id: count
                        anchors.centerIn: parent
                        text: center.hub.history.length > 999 ? "999+" : center.hub.history.length
                        color: Theme.onAccent
                        font.family: Appearance.uiFont
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }
            FooterChip {
                objectName: "date-center-tab-calendar"
                fill: Appearance.control
                symbol: "calendar_month"
                text: calendar.day
                chosen: !center.listing
                Accessible.name: Language.t("Calendario")
                onClicked: center.hub.dateTab = "calendar"
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 24
                color: Appearance.divider
            }
            FooterChip {
                id: quietButton
                objectName: "date-center-quiet"
                property string hint: center.hub.quiet ? Language.t("No molestar: activado") : Language.t("No molestar: desactivado")
                fill: Appearance.control
                symbol: "bedtime"
                chosen: center.hub.quiet
                Accessible.name: hint
                onClicked: {
                    center.hub.quiet = !center.hub.quiet;
                    if (center.hub.quiet) center.hub.toastIds = [];
                }
                ControlToolTip {
                    parent: quietButton
                    text: quietButton.hint
                    visible: quietButton.hovered
                }
            }
            FooterChip {
                id: clearButton
                objectName: "date-center-clear"
                fill: Appearance.control
                symbol: "delete"
                enabled: center.hub.history.length > 0
                Accessible.name: Language.t("Borrar todo")
                onClicked: clearAll.start()
                ControlToolTip {
                    parent: clearButton
                    text: Language.t("Borrar todo")
                    visible: clearButton.hovered
                }
            }
        }
    }
    CalendarContent {
        id: calendar
        objectName: "date-center-calendar"
        visible: !center.listing
        fill: true
        store: center.barWindow.ticktick ?? null
        active: center.planning
        title: stamp
        showClose: false
        y: 0
        width: parent.width
        height: bar.y - center.sectionGap
        onCloseRequested: center.visible = false
    }
}
