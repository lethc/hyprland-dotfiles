pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services/DesktopAgenda.js" as Agenda
import "countdowns"

// How many TickTick tasks were finished in each of the last seven days.
DesktopWidget {
    id: widget

    widgetId: "progress"
    readonly property var store: board.store
    readonly property var progress: Agenda.progress(store.recentTasks, store.today)

    ready: store.recentTasks !== null && store.today !== ""
    width: Math.round(284 * unit)
    height: Math.round(146 * unit)

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    WidgetHeader {
        id: header
        width: parent.width
        unit: widget.unit
        title: Language.tr("Progreso", "Progress")
        count: Language.tr(widget.progress.today + " hoy · " + widget.progress.total + " en 7 días", widget.progress.today + " today · " + widget.progress.total + " in 7 days")
    }
    Row {
        id: bars
        x: 16 * widget.unit
        y: header.height + 4 * widget.unit
        width: parent.width - 2 * x
        height: parent.height - y - 10 * widget.unit
        spacing: 8 * widget.unit
        Repeater {
            model: widget.progress.days
            Item {
                id: day
                required property var modelData
                readonly property color ink: modelData.today ? Theme.accent : Theme.muted
                objectName: "progress-day"
                width: (bars.width - 6 * bars.spacing) / 7
                height: bars.height
                Accessible.role: Accessible.StaticText
                Accessible.name: Agenda.dayLabel(modelData.day, widget.store.today, Language) + ": " + modelData.count
                Rectangle {
                    id: bar
                    readonly property real room: day.height - 32 * widget.unit
                    objectName: "progress-bar"
                    anchors.bottom: letter.top
                    anchors.bottomMargin: 3 * widget.unit
                    width: parent.width
                    // An empty day keeps a line at the bottom.
                    height: day.modelData.count ? Math.max(5 * widget.unit, room * day.modelData.count / widget.progress.most) : 2 * widget.unit
                    radius: DesktopStyle.i3 ? 0 : Math.min(4 * widget.unit, height / 2)
                    color: day.modelData.today && day.modelData.count ? Theme.accent : Theme.alpha(Theme.accent, day.modelData.count ? .4 : .25)
                }
                CountdownLabel {
                    visible: day.modelData.count > 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: bar.top
                    anchors.bottomMargin: 1 * widget.unit
                    text: day.modelData.count
                    color: day.ink
                    font.pixelSize: 10 * widget.unit
                }
                CountdownLabel {
                    id: letter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: new Date(day.modelData.day + "T12:00:00").toLocaleDateString(Language.locale, "ddd").charAt(0).toUpperCase()
                    color: day.ink
                    font.pixelSize: 10 * widget.unit
                    font.weight: day.modelData.today ? Font.DemiBold : Font.Normal
                }
            }
        }
    }
}
