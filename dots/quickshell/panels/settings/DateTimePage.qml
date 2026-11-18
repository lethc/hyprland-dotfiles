pragma ComponentBehavior: Bound
import Quickshell.Io
import QtQuick
import "../../core"
import "../../widgets"
import "../../core/ClockFormat.js" as ClockFormat

// A large live clock, then the bar clock's format and the time zone.
SettingsPage {
    id: page
    property date now: new Date()
    property string timezone: ""
    readonly property var clock: AppearanceSettings.clock
    function set(key, value) {
        AppearanceSettings.setClockOption(key, value);
    }
    Timer {
        interval: 1000
        running: page.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: page.now = new Date()
    }
    Process {
        running: true
        command: ["timedatectl", "show", "-p", "Timezone", "--value"]
        stdout: StdioCollector {
            onStreamFinished: page.timezone = this.text.trim()
        }
    }
    Column {
        width: parent.width
        spacing: 4
        Text {
            text: page.now.toLocaleTimeString(Language.locale, page.clock.clock24Hour ? "HH:mm:ss" : "h:mm:ss AP")
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 44
        }
        Text {
            text: page.now.toLocaleDateString(Language.locale, "dddd, d MMMM yyyy")
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 14
        }
    }
    SettingsGroup {
        title: Language.tr("Reloj de la barra", "Bar clock")
        SettingsRow {
            title: Language.tr("Vista previa", "Preview")
            Text {
                objectName: "clock-preview"
                anchors.verticalCenter: parent.verticalCenter
                text: ClockFormat.format(page.now, Language.locale, AppearanceSettings.snapshot)
                color: Theme.accent
                font.family: "Google Sans Flex"
                font.pixelSize: 13
                font.bold: true
            }
        }
        SettingsRow {
            title: Language.tr("Formato de 24 horas", "24-hour format")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clock24Hour; onToggled: page.set("clock24Hour", checked) }
        }
        SettingsRow {
            title: Language.tr("Mostrar la hora", "Show the time")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowTime; onToggled: page.set("clockShowTime", checked) }
        }
        SettingsRow {
            visible: page.clock.clockShowTime
            title: Language.tr("Mostrar segundos", "Show seconds")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowSeconds; onToggled: page.set("clockShowSeconds", checked) }
        }
        SettingsRow {
            visible: page.clock.clockShowTime && !page.clock.clock24Hour
            title: Language.tr("Mostrar a. m. / p. m.", "Show AM / PM")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowPeriod; onToggled: page.set("clockShowPeriod", checked) }
        }
        SettingsRow {
            title: Language.tr("Mostrar el día de la semana", "Show the weekday")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowWeekday; onToggled: page.set("clockShowWeekday", checked) }
        }
        SettingsRow {
            visible: page.clock.clockShowWeekday
            title: Language.tr("Nombre del día", "Weekday name")
            SettingsCombo {
                options: [{value: "long", label: Language.tr("Completo", "Full")}, {value: "short", label: Language.tr("Abreviado", "Short")}]
                value: page.clock.clockWeekdayStyle
                onPicked: v => page.set("clockWeekdayStyle", v)
            }
        }
        SettingsRow {
            title: Language.tr("Mostrar la fecha", "Show the date")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowDate; onToggled: page.set("clockShowDate", checked) }
        }
        SettingsRow {
            visible: page.clock.clockShowDate
            title: Language.tr("Formato de fecha", "Date format")
            SettingsCombo {
                options: [{value: "text", label: Language.tr("17 nov", "17 Nov")}, {value: "dmy", label: "17/11"}, {value: "mdy", label: "11/17"}]
                value: page.clock.clockDateFormat
                onPicked: v => page.set("clockDateFormat", v)
            }
        }
        SettingsRow {
            visible: page.clock.clockShowDate
            title: Language.tr("Mostrar el año", "Show the year")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowYear; onToggled: page.set("clockShowYear", checked) }
        }
        SettingsRow {
            title: Language.tr("Orden", "Order")
            SettingsCombo {
                options: [{value: "date-time", label: Language.tr("Fecha · hora", "Date · time")}, {value: "time-date", label: Language.tr("Hora · fecha", "Time · date")}]
                value: page.clock.clockOrder
                onPicked: v => page.set("clockOrder", v)
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Zona horaria", "Time zone")
        SettingsRow {
            title: Language.tr("Zona horaria del sistema", "System time zone")
            detail: Language.tr("Se cambia con timedatectl set-timezone", "Change it with timedatectl set-timezone")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: page.timezone.replace(/_/g, " ") || "—"
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 12
            }
        }
    }
}
