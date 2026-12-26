pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services/DesktopAgenda.js" as Agenda
import "countdowns"

// The open TickTick tasks of each day of the week and the next ones. A click on
// a day shows its tasks; the wheel goes to other weeks.
DesktopWidget {
    id: widget

    widgetId: "week"
    readonly property var store: board.store
    property int offset: 0
    property string chosen: ""
    readonly property var week: Agenda.week(store.scheduledTasks || [], store.today, offset, Language.locale.firstDayOfWeek)
    readonly property var next: Agenda.agenda(store.scheduledTasks || [], store.today, "")
    readonly property var entries: chosen ? Agenda.agenda(store.scheduledTasks || [], store.today, chosen) : next
    readonly property real chrome: header.height + strip.height + 18 * unit

    ready: store.scheduledTasks !== null && store.today !== ""
    rowHeight: 26 * unit
    // Choosing a day never makes it smaller.
    wantedRows: Math.max(1, Math.min(3, Math.max(next.length, entries.length)))
    leastRows: 2
    naturalHeight: Math.round(chrome + wantedRows * rowHeight)
    width: Math.round(284 * unit)
    height: Math.round(chrome + rows * rowHeight)
    onTurned: steps => {
        offset = Math.max(-4, Math.min(52, offset + steps));
        chosen = "";
    }
    Connections {
        target: widget.store
        function onTodayChanged() {
            widget.offset = 0;
            widget.chosen = "";
        }
    }

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    WidgetHeader {
        id: header
        width: parent.width
        unit: widget.unit
        title: Agenda.weekTitle(widget.week, widget.offset, Language)
        count: widget.week.total === 1 ? Language.tr("1 tarea", "1 task") : Language.tr(widget.week.total + " tareas", widget.week.total + " tasks")
        // Of the chosen day; the next tasks are always more than fit.
        hiddenRows: widget.chosen ? Math.max(0, widget.entries.length - widget.rows) : 0
    }
    Row {
        id: strip
        x: 10 * widget.unit
        y: header.height
        width: parent.width - 2 * x
        height: 54 * widget.unit
        Repeater {
            model: widget.week.days
            Rectangle {
                id: day
                required property var modelData
                readonly property bool picked: widget.chosen === modelData.day
                objectName: "week-day"
                width: strip.width / 7
                height: strip.height
                radius: DesktopStyle.i3 ? 0 : 9 * widget.unit
                color: modelData.today ? Theme.alpha(Theme.accent, .22) : press.containsMouse ? Theme.alpha(Theme.text, .08) : "transparent"
                border.width: picked ? 1 : 0
                border.color: Theme.accent
                opacity: modelData.past && !modelData.count ? .55 : 1
                Accessible.role: Accessible.Button
                Accessible.name: Agenda.dayLabel(modelData.day, widget.store.today, Language) + ", " + modelData.count
                Column {
                    y: 6 * widget.unit
                    width: parent.width
                    CountdownLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: new Date(day.modelData.day + "T12:00:00").toLocaleDateString(Language.locale, "ddd").charAt(0).toUpperCase()
                        color: day.modelData.today ? Theme.accent : Theme.muted
                        font.pixelSize: 10 * widget.unit
                    }
                    CountdownLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: day.modelData.number
                        font.pixelSize: 14 * widget.unit
                        font.weight: day.modelData.today ? Font.DemiBold : Font.Normal
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6 * widget.unit
                    spacing: 3 * widget.unit
                    Repeater {
                        model: Math.min(3, day.modelData.count)
                        Rectangle {
                            width: 4 * widget.unit
                            height: width
                            radius: width / 2
                            color: day.modelData.past ? Theme.red : Theme.accent
                        }
                    }
                }
                MouseArea {
                    id: press
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: widget.chosen = day.picked ? "" : day.modelData.day
                }
            }
        }
    }
    CountdownLabel {
        objectName: "week-empty"
        visible: widget.entries.length === 0
        x: 16 * widget.unit
        y: list.y
        height: widget.rowHeight
        width: parent.width - 2 * x
        verticalAlignment: Text.AlignVCenter
        text: widget.chosen ? Language.tr("Nada ese día", "Nothing that day") : Language.tr("Nada a la vista", "Nothing ahead")
        color: Theme.muted
        font.pixelSize: 12 * widget.unit
    }
    Column {
        id: list
        y: header.height + strip.height + 8 * widget.unit
        width: parent.width
        Repeater {
            model: widget.entries.slice(0, widget.rows)
            Item {
                id: row
                required property var modelData
                objectName: "week-row"
                width: list.width
                height: widget.rowHeight
                CountdownLabel {
                    id: when
                    x: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: 66 * widget.unit
                    text: Agenda.dayLabel(row.modelData.day, widget.store.today, Language)
                    color: Theme.muted
                    font.pixelSize: 11 * widget.unit
                }
                CountdownLabel {
                    x: 86 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: clock.x - x - 8 * widget.unit
                    text: row.modelData.task.title
                    font.pixelSize: 13 * widget.unit
                }
                CountdownLabel {
                    id: clock
                    anchors.right: parent.right
                    anchors.rightMargin: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.task.time
                    color: Theme.muted
                    font.pixelSize: 11 * widget.unit
                }
            }
        }
    }
}
