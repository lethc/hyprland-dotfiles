import QtQuick
import "../../core"
import "../../services/DesktopAgenda.js" as Agenda
import "countdowns"

// The timed TickTick task under way, or how long until the next one today, and
// what comes after it.
DesktopWidget {
    id: widget

    widgetId: "now"
    readonly property var store: board.store
    readonly property var moment: Agenda.moment(store.scheduledTasks, store.minute)
    readonly property var task: moment.task
    readonly property real pad: 16 * unit

    ready: store.scheduledTasks !== null
    width: Math.round(284 * unit)
    height: Math.round(rows.height + 24 * unit)

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    Column {
        id: rows
        x: widget.pad
        y: 12 * widget.unit
        width: parent.width - 2 * x
        Item {
            width: parent.width
            height: 26 * widget.unit
            CountdownLabel {
                objectName: "now-headline"
                width: parent.width - stage.width - 8 * widget.unit
                anchors.verticalCenter: parent.verticalCenter
                text: widget.task ? Agenda.headline(widget.moment, Language) : Language.tr("Sin más horas hoy", "Nothing else timed today")
                font.pixelSize: (widget.task ? 20 : 15) * widget.unit
                font.weight: widget.task ? Font.Medium : Font.DemiBold
            }
            CountdownLabel {
                id: stage
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: !widget.task ? "" : widget.moment.running ? Language.tr("En curso", "Under way") : Language.tr("Lo siguiente", "Up next")
                color: widget.moment.running ? Theme.accent : Theme.muted
                font.pixelSize: 11 * widget.unit
            }
        }
        CountdownLabel {
            objectName: "now-title"
            visible: !!widget.task
            width: parent.width
            text: widget.task?.title ?? ""
            font.pixelSize: 14 * widget.unit
        }
        CountdownLabel {
            visible: !!widget.task
            width: parent.width
            text: widget.task ? Agenda.clock(widget.task) + (widget.task.projectName ? " · " + widget.task.projectName : "") : ""
            color: Theme.muted
            font.pixelSize: 11 * widget.unit
        }
        Item {
            visible: !!widget.task
            width: parent.width
            height: 18 * widget.unit
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4 * widget.unit
                radius: DesktopStyle.i3 ? 0 : height / 2
                color: Theme.alpha(Theme.text, .14)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, widget.moment.share))
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }
        }
        Item {
            visible: !!widget.moment.after
            width: parent.width
            height: 18 * widget.unit
            CountdownLabel {
                id: afterDay
                anchors.verticalCenter: parent.verticalCenter
                text: !widget.moment.after ? "" : widget.moment.after.date > widget.store.today
                    ? Agenda.dayLabel(widget.moment.after.date, widget.store.today, Language) : Language.tr("Después", "Then")
                color: Theme.muted
                font.pixelSize: 11 * widget.unit
            }
            CountdownLabel {
                objectName: "now-after"
                x: afterDay.width + 8 * widget.unit
                anchors.verticalCenter: parent.verticalCenter
                width: afterTime.x - x - 8 * widget.unit
                text: widget.moment.after?.title ?? ""
                font.pixelSize: 11 * widget.unit
            }
            CountdownLabel {
                id: afterTime
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: widget.moment.after?.time ?? ""
                color: Theme.muted
                font.pixelSize: 11 * widget.unit
            }
        }
    }
}
