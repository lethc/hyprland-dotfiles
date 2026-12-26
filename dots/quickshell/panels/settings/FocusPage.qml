pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/FocusTimer.js" as Logic

// The focus timer of the desktop.
SettingsPage {
    id: page
    property var desktopFiles: null
    readonly property bool ready: !!desktopFiles && desktopFiles.preferencesReady
    readonly property bool desktopOff: ready && !desktopFiles.enabled
    readonly property bool shown: ready && desktopFiles.enabled && desktopFiles.widgetEnabled("focus")
    readonly property var options: ready ? desktopFiles.widgetOptions("focus") : ({})
    readonly property var lengths: Logic.lengths(options)

    function minutes(list, value) {
        return (list.includes(value) ? list : list.concat([value]).sort((a, b) => a - b)).map(n => ({value: n, label: n + " min"}));
    }
    SettingsGroup {
        title: Language.tr("Enfoque", "Focus")
        SettingsRow {
            title: Language.tr("Widget de enfoque", "Focus widget")
            detail: page.desktopOff ? Language.tr("Activa antes el widget de escritorio, en Escritorio", "Turn on the desktop widget first, in Desktop")
                : Language.tr("Clic derecho en el widget para elegir la tarea, o ▶ en una tarea de Hoy", "Right-click the widget to choose the task, or ▶ on a task of Today")
            DesktopSwitch {
                objectName: "focus-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: page.ready && !page.desktopOff
                checked: page.shown
                onToggled: {
                    page.desktopFiles.setWidgetEnabled("focus", checked);
                    checked = Qt.binding(() => page.shown);
                }
                Accessible.name: Language.tr("Widget de enfoque", "Focus widget")
            }
        }
    }
    SettingsGroup {
        visible: page.shown
        title: Language.tr("Duración", "Length")
        detail: Language.tr("Los cambios valen desde la siguiente sesión o descanso", "Changes apply from the next session or rest")
        SettingsRow {
            title: Language.tr("Sesión", "Session")
            SettingsCombo {
                objectName: "focus-work"
                options: page.minutes([15, 20, 25, 30, 45, 50, 60, 90], page.lengths.work)
                value: page.lengths.work
                onPicked: v => page.desktopFiles.updateWidget("focus", {work: v})
            }
        }
        SettingsRow {
            title: Language.tr("Descanso", "Rest")
            SettingsCombo {
                objectName: "focus-rest"
                options: page.minutes([3, 5, 10, 15], page.lengths.rest)
                value: page.lengths.rest
                onPicked: v => page.desktopFiles.updateWidget("focus", {rest: v})
            }
        }
        SettingsRow {
            title: Language.tr("Descanso largo", "Long rest")
            SettingsCombo {
                objectName: "focus-long"
                options: page.minutes([10, 15, 20, 30], page.lengths.long)
                value: page.lengths.long
                onPicked: v => page.desktopFiles.updateWidget("focus", {long: v})
            }
        }
        SettingsRow {
            title: Language.tr("Sesiones hasta el descanso largo", "Sessions until the long rest")
            SettingsCombo {
                objectName: "focus-rounds"
                options: [2, 3, 4, 5, 6].map(n => ({value: n, label: String(n)}))
                value: page.lengths.rounds
                onPicked: v => page.desktopFiles.updateWidget("focus", {rounds: v})
            }
        }
    }
    SettingsGroup {
        visible: page.shown
        title: "TickTick"
        SettingsRow {
            title: Language.tr("Guardar las sesiones en TickTick", "Keep the sessions in TickTick")
            detail: Language.tr("Las de 5 minutos o más, en las estadísticas de enfoque", "The ones of 5 minutes or more, in the focus statistics")
            DesktopSwitch {
                objectName: "focus-save"
                anchors.verticalCenter: parent.verticalCenter
                checked: page.options.save !== false
                onToggled: {
                    page.desktopFiles.updateWidget("focus", {save: checked});
                    checked = Qt.binding(() => page.options.save !== false);
                }
                Accessible.name: Language.tr("Guardar las sesiones en TickTick", "Keep the sessions in TickTick")
            }
        }
    }
}
