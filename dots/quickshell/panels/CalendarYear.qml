pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"
import "../services/TickTickAgenda.js" as Agenda

// A whole year at a glance: the more tasks a day had (completed) or has
// (pending), the stronger its square. Red edges mark overdue ones.
Item {
    id: heat

    property int year: today.getFullYear()
    property date today: new Date()
    property date selected: new Date()
    property var locale: Qt.locale()
    // "YYYY-MM-DD" -> tasks, as TickTickAgenda.byDay groups them.
    property var pending: ({})
    property var done: ({})
    signal picked(date day)

    function dateAt(month, day) {
        return new Date(year, month, day, 12);
    }
    function level(total) {
        return !total ? 0 : total === 1 ? 1 : total <= 3 ? 2 : total <= 6 ? 3 : 4;
    }
    function shade(value) {
        return value ? Theme.alpha(Theme.accent, [.3, .5, .75, 1][value - 1]) : Appearance.control;
    }
    function summary(date, finished, waiting) {
        const parts = [date.toLocaleDateString(heat.locale, "ddd d MMM")];
        if (finished)
            parts.push(finished + Language.tr(finished === 1 ? " completada" : " completadas", " completed"));
        if (waiting)
            parts.push(waiting + Language.tr(waiting === 1 ? " pendiente" : " pendientes", " pending"));
        return parts.join(" · ");
    }

    Grid {
        id: months
        width: parent.width
        height: legend.y - 6
        columns: 3
        columnSpacing: 10
        rowSpacing: 6
        Repeater {
            model: 12
            Item {
                id: month
                required property int index
                readonly property int offset: (heat.dateAt(index, 1).getDay() + 6) % 7
                readonly property int days: heat.dateAt(index + 1, 0).getDate()
                width: (months.width - 2 * months.columnSpacing) / 3
                height: (months.height - 3 * months.rowSpacing) / 4
                Text {
                    text: heat.dateAt(month.index, 1).toLocaleDateString(heat.locale, "MMMM")
                    color: heat.year === heat.today.getFullYear() && month.index === heat.today.getMonth() ? Theme.accent : Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 11
                    font.bold: true
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: heat.picked(heat.dateAt(month.index, 1))
                    }
                }
                Repeater {
                    model: month.days
                    Rectangle {
                        id: square
                        required property int index
                        readonly property date date: heat.dateAt(month.index, index + 1)
                        readonly property string day: Agenda.key(date)
                        readonly property int finished: (heat.done[day] || []).length
                        readonly property var waiting: heat.pending[day] || []
                        readonly property int total: finished + waiting.length
                        readonly property bool late: waiting.some(task => task.overdue)
                        readonly property bool current: day === Agenda.key(heat.today)
                        readonly property int slot: month.offset + index
                        readonly property real cellWidth: month.width / 7
                        readonly property real cellHeight: (month.height - 16) / 6
                        objectName: "year-day-" + day
                        width: Math.floor(Math.min(cellWidth, cellHeight)) - 1
                        height: width
                        x: (slot % 7) * cellWidth + (cellWidth - width) / 2
                        y: 16 + Math.floor(slot / 7) * cellHeight + (cellHeight - height) / 2
                        radius: DesktopStyle.i3 ? 0 : 3
                        color: heat.shade(heat.level(total))
                        border.width: late || current || hover.containsMouse ? 1 : 0
                        border.color: late ? Theme.red : Theme.text
                        Text {
                            anchors.centerIn: parent
                            text: square.index + 1
                            color: heat.level(square.total) > 2 ? Theme.onAccent : square.total ? Theme.text : Theme.muted
                            font.family: Appearance.uiFont
                            font.pixelSize: Math.min(11, Math.max(8, Math.floor(square.width * .55)))
                        }
                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: heat.picked(square.date)
                            onContainsMouseChanged: {
                                if (containsMouse) {
                                    tip.parent = square;
                                    tip.text = heat.summary(square.date, square.finished, square.waiting.length);
                                }
                                tip.visible = containsMouse;
                            }
                        }
                    }
                }
            }
        }
    }
    ControlToolTip {
        id: tip
        objectName: "year-tip"
        visible: false
    }
    Row {
        id: legend
        y: parent.height - height
        height: 14
        spacing: 4
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Menos", "Less")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 10
        }
        Repeater {
            model: 5
            Rectangle {
                required property int index
                anchors.verticalCenter: parent.verticalCenter
                width: 11
                height: 11
                radius: DesktopStyle.i3 ? 0 : 3
                color: heat.shade(index)
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Más", "More")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 10
        }
        Item {
            width: 10
            height: 1
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 11
            height: 11
            radius: DesktopStyle.i3 ? 0 : 3
            color: Appearance.control
            border.width: 1
            border.color: Theme.red
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Atrasada", "Overdue")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 10
        }
    }
}
