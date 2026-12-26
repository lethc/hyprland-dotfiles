import QtQuick
import "../../core"
import "../../services/FocusTimer.js" as Logic
import "countdowns"

// The focus timer: sessions of work and rests, linked to a TickTick task.
DesktopWidget {
    id: widget

    widgetId: "focus"
    readonly property var timer: board.store.focus
    readonly property string phase: timer?.phase ?? "idle"
    readonly property bool running: !!timer && timer.active && !timer.paused

    ready: !!timer
    width: Math.round(284 * unit)
    height: Math.round(118 * unit)

    CountdownPanel {
        anchors.fill: parent
        unit: widget.unit
    }
    CountdownRing {
        id: ring
        x: 16 * widget.unit
        anchors.verticalCenter: parent.verticalCenter
        width: 86 * widget.unit
        height: width
        thickness: 6 * widget.unit
        value: widget.phase === "idle" ? 0 : widget.timer.share
        color: widget.phase === "rest" ? Theme.blue : Theme.accent
        opacity: widget.timer?.paused ? .55 : 1
        CountdownLabel {
            objectName: "focus-digits"
            anchors.centerIn: parent
            text: widget.timer?.digits ?? ""
            font.pixelSize: (text.length > 5 ? 16 : 20) * widget.unit
            font.weight: Font.Medium
            font.features: ({tnum: 1})
        }
    }
    Column {
        id: labels
        x: 118 * widget.unit
        y: 15 * widget.unit
        width: parent.width - x - 14 * widget.unit
        spacing: 2 * widget.unit
        CountdownLabel {
            id: name
            objectName: "focus-task"
            width: parent.width
            text: widget.phase === "rest" ? Language.tr("Descanso", "Rest") : widget.timer?.task?.title ?? Language.tr("Elegir una tarea", "Choose a task")
            color: widget.phase !== "rest" && !widget.timer?.task ? Theme.muted : Theme.text
            font.pixelSize: 14 * widget.unit
            // The menu of the widget has the tasks of today.
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    const p = mapToItem(widget.board, event.x, event.y);
                    widget.board.menuRequested("focus", p.x, p.y);
                }
            }
        }
        CountdownLabel {
            objectName: "focus-round"
            width: parent.width
            text: widget.timer?.paused ? Language.tr("En pausa", "Paused")
                : Language.tr("Sesión " + widget.timer?.timer.round + " de " + widget.timer?.lengths.rounds, "Session " + widget.timer?.timer.round + " of " + widget.timer?.lengths.rounds)
            color: Theme.muted
            font.pixelSize: 11 * widget.unit
        }
        CountdownLabel {
            objectName: "focus-total"
            width: parent.width
            text: Language.tr("Hoy ", "Today ") + Logic.total(widget.timer?.seconds ?? 0)
            color: Theme.muted
            font.pixelSize: 11 * widget.unit
        }
    }
    Row {
        x: labels.x - 4 * widget.unit
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12 * widget.unit
        spacing: 6 * widget.unit
        WidgetButton {
            objectName: "focus-toggle"
            unit: widget.unit
            primary: true
            symbol: widget.running ? "pause" : "play_arrow"
            label: widget.running ? Language.tr("Pausar", "Pause") : widget.timer?.paused ? Language.tr("Continuar", "Resume") : Language.tr("Empezar", "Start")
            onClicked: widget.timer.toggle()
        }
        WidgetButton {
            objectName: "focus-skip"
            visible: widget.phase !== "idle"
            unit: widget.unit
            symbol: "skip_next"
            label: widget.phase === "rest" ? Language.tr("Saltar el descanso", "Skip the rest") : Language.tr("Pasar al descanso", "Go to the rest")
            onClicked: widget.timer.skip()
        }
        WidgetButton {
            objectName: "focus-stop"
            visible: widget.phase !== "idle"
            unit: widget.unit
            symbol: "stop"
            label: Language.tr("Terminar", "Stop")
            onClicked: widget.timer.stop()
        }
    }
}
