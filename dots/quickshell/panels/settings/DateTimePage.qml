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
    // An afternoon hour, so 12 and 24 hours look different.
    readonly property date sample: {
        const date = new Date();
        date.setHours(17, 5, 0);
        return date;
    }
    function example(pattern) {
        return sample.toLocaleString(Language.locale, pattern);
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
            font.family: Appearance.uiFont
            font.pixelSize: 44
        }
        Text {
            text: page.now.toLocaleDateString(Language.locale, "dddd, d MMMM yyyy")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 14
        }
    }
    SettingsGroup {
        title: Language.tr("Reloj de la barra", "Bar clock")
        SettingsRow {
            title: Language.tr("Vista previa", "Preview")
            ConfirmButton {
                objectName: "clock-reset"
                anchors.verticalCenter: parent.verticalCenter
                visible: ClockFormat.changed(AppearanceSettings.snapshot)
                flat: !armed
                label: Language.tr("Restablecer", "Reset")
                onConfirmed: AppearanceSettings.resetClock()
            }
            Text {
                objectName: "clock-preview"
                anchors.verticalCenter: parent.verticalCenter
                text: ClockFormat.format(page.now, Language.locale, AppearanceSettings.snapshot)
                color: Theme.accent
                font.family: Appearance.uiFont
                font.pixelSize: 13
                font.bold: true
            }
        }
        ClockChoice {
            part: "weekday"
            title: Language.tr("Día de la semana", "Day of the week")
            labels: ({short: page.example("ddd"), long: page.example("dddd")})
        }
        ClockChoice {
            part: "date"
            title: Language.tr("Fecha", "Date")
            labels: ({text: page.example("d MMM"), dmy: page.example("dd/MM") + Language.tr(" · día/mes", " · day/month"), mdy: page.example("MM/dd") + Language.tr(" · mes/día", " · month/day")})
        }
        SettingsRow {
            objectName: "clock-year"
            visible: page.clock.clockShowDate
            title: Language.tr("Mostrar el año", "Show the year")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowYear; onToggled: page.set("clockShowYear", checked) }
        }
        ClockChoice {
            part: "time"
            title: Language.tr("Hora", "Time")
            labels: ({"12h": page.example("h:mm AP"), "12h-plain": page.example("h:mm AP").replace(/\s.*$/, "") + Language.tr(" · sin a. m. / p. m.", " · without AM / PM"), "24h": page.example("HH:mm") + Language.tr(" · 24 horas", " · 24-hour")})
        }
        SettingsRow {
            objectName: "clock-seconds"
            visible: page.clock.clockShowTime
            title: Language.tr("Mostrar segundos", "Show seconds")
            DesktopSwitch { anchors.verticalCenter: parent.verticalCenter; checked: page.clock.clockShowSeconds; onToggled: page.set("clockShowSeconds", checked) }
        }
        SettingsRow {
            objectName: "clock-order"
            visible: page.clock.clockShowTime && (page.clock.clockShowDate || page.clock.clockShowWeekday)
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
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
        }
    }
}
