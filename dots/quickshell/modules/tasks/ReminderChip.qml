pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// Bar chip left of the tray: slides in when the shared reminder fires
// (lead times before a timed task, plus TickTick's own reminders) and hides
// again after a while. Hover keeps it; click opens the task panel.
Item {
    id: chip
    required property var store
    signal openRequested

    readonly property var task: store.reminderTask
    readonly property bool active: store.reminderVisible && !!task && !PresentationMode.active
    readonly property bool started: task ? store.minutesUntil(task) <= 0 : false
    readonly property real fullWidth: tile.implicitWidth

    implicitHeight: Appearance.barControlHeight
    implicitWidth: active ? fullWidth : 0
    visible: implicitWidth > 0.5
    clip: true
    Behavior on implicitWidth {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    BarTile {
        id: tile
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        opacity: chip.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        interactive: true
        secondaryClick: true
        emphasized: chip.started
        tiled: DesktopStyle.skyline
        active: chip.started
        fill: chip.started ? Theme.alpha(Theme.accent, .22) : tiled ? "transparent" : Appearance.control
        icon: chip.started ? "notifications_active" : "alarm"
        label: chip.task ? chip.store.relative(chip.task) + " · " + elided.text : ""
        tooltipText: chip.task ? chip.task.title + "\n" + chip.task.time + (chip.task.until ? "–" + chip.task.until : "")
            + (chip.task.projectName ? " · " + chip.task.projectName : "")
            + "\n" + Language.tr("Clic: ver tareas · Clic derecho: ocultar", "Click: show tasks · Right click: dismiss") : ""
        onClicked: {
            chip.store.dismissReminder();
            chip.openRequested();
        }
        onRightClicked: chip.store.dismissReminder()
        onHoveredChanged: chip.store.reminderHeld = hovered
    }
    // Keep long titles short in the bar; the tooltip has the full text.
    TextMetrics {
        id: elided
        font.family: Appearance.uiFont
        font.pixelSize: 12
        elide: Text.ElideRight
        elideWidth: 220
        text: chip.task ? chip.task.title : ""
    }
}
