pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../panels"

// A transparent, full-height rail. Only the header and notification cards paint
// a surface; the unused part of the screen stays visible and outside the mask.
AnimatedPopup {
    id: center

    required property var barWindow
    property var expandedKeys: []
    required property var hub
    readonly property int headerHeight: 76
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
        Region { item: notificationHit }
        Region { item: calendar }
    }


    onVisibleChanged: {
        if (visible) {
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

        Text {
            x: 16
            y: 12
            width: parent.width - 68
            text: Language.t("Notificaciones · ") + center.hub.history.length
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 17
            font.weight: Font.DemiBold
            elide: Text.ElideRight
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
            y: 40
            width: parent.width - 24
            spacing: 8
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
        height: Math.max(40, calendar.y - center.sectionGap - y)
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
        visible: center.hub.history.length === 0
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
    CalendarContent {
        id: calendar
        objectName: "date-center-calendar"
        compact: center.barWindow.screen.height < 900
        showClose: false
        width: parent.width
        height: implicitHeight
        y: parent.height - height
        onCloseRequested: center.visible = false
    }
}
