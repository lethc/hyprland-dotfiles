pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../services/Countdowns.js" as Countdowns
import "../../services/DesktopWidgets.js" as Logic
import "countdowns"

// Today's TickTick habits: the progress or the streak of each one, and a button
// that adds a step towards the goal (or clears a reached one).
DesktopWidget {
    id: widget

    widgetId: "habits"
    readonly property var store: board.store
    // The ones still to do come first.
    readonly property var entries: (store.habits || []).filter(habit => !habit.done).concat((store.habits || []).filter(habit => habit.done))
    readonly property int reached: entries.filter(habit => habit.done).length
    readonly property int total: entries.length
    property int offset: 0
    readonly property int start: Math.max(0, Math.min(offset, total - rows))
    readonly property real chrome: header.height + 8 * unit

    ready: store.habits !== null
    rowHeight: 44 * unit
    wantedRows: Math.max(1, Math.min(5, total))
    leastRows: 2
    naturalHeight: Math.round(chrome + wantedRows * rowHeight)
    width: Math.round(284 * unit)
    height: Math.round(chrome + rows * rowHeight)
    onTurned: steps => offset = Math.max(0, Math.min(total - rows, start + steps))

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    WidgetHeader {
        id: header
        width: parent.width
        unit: widget.unit
        title: Language.tr("Hábitos", "Habits")
        count: Logic.counter(widget.reached, widget.total, Language)
        complete: widget.total > 0 && widget.reached === widget.total
        hiddenRows: Math.max(0, widget.total - widget.rows)
    }
    CountdownLabel {
        objectName: "habits-empty"
        visible: widget.total === 0
        x: 16 * widget.unit
        y: header.height
        width: parent.width - 2 * x
        height: widget.rowHeight
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        text: widget.store.hasHabits ? Language.tr("Hoy no toca ninguno", "None are due today")
            : Language.tr("Aún no tienes hábitos. Doble clic para crearlos en TickTick", "No habits yet. Double-click to create them in TickTick")
        color: Theme.muted
        font.pixelSize: 12 * widget.unit
    }
    Column {
        id: list
        y: header.height
        width: parent.width
        Repeater {
            model: widget.entries.slice(widget.start, widget.start + widget.rows)
            Item {
                id: row
                required property var modelData
                readonly property color ink: Countdowns.ink(modelData, Appearance.light, Theme.accent)
                objectName: "habit-row"
                width: list.width
                height: widget.rowHeight
                Rectangle {
                    id: tile
                    x: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30 * widget.unit
                    height: width
                    radius: DesktopStyle.i3 ? 0 : 9 * widget.unit
                    color: Theme.alpha(row.ink, .18)
                    Text {
                        anchors.centerIn: parent
                        text: Logic.habitIcon(row.modelData)
                        color: row.ink
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 18 * widget.unit
                    }
                }
                Column {
                    x: 56 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: mark.x - x - 10 * widget.unit
                    CountdownLabel {
                        width: parent.width
                        text: row.modelData.name
                        color: row.modelData.done ? Theme.muted : Theme.text
                        font.pixelSize: 13 * widget.unit
                    }
                    CountdownLabel {
                        width: parent.width
                        text: Logic.habitDetail(row.modelData, Language)
                        color: Theme.muted
                        font.pixelSize: 11 * widget.unit
                    }
                }
                // The ring fills with each step towards the goal.
                CountdownRing {
                    id: mark
                    anchors.right: parent.right
                    anchors.rightMargin: 16 * widget.unit
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28 * widget.unit
                    height: width
                    thickness: 2.4 * widget.unit
                    value: row.modelData.done ? 1 : row.modelData.goal > 0 ? row.modelData.value / row.modelData.goal : 0
                    color: row.ink
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: row.modelData.name
                    Accessible.checked: row.modelData.done
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.alpha(row.ink, row.modelData.done ? .22 : press.containsMouse ? .18 : 0)
                    }
                    Text {
                        anchors.centerIn: parent
                        text: row.modelData.done ? "check" : row.modelData.numeric ? "add" : "check"
                        color: row.modelData.done ? row.ink : press.containsMouse ? Theme.text : Theme.muted
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 16 * widget.unit
                    }
                    MouseArea {
                        id: press
                        objectName: "habit-check"
                        anchors.fill: parent
                        anchors.margins: -5 * widget.unit
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widget.store.habitChecked(row.modelData)
                    }
                }
            }
        }
    }
}
