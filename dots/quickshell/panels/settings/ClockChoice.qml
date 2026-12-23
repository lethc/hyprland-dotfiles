import QtQuick
import "../../core"
import "../../widgets"
import "../../core/ClockFormat.js" as ClockFormat

// One part of the bar clock ("weekday", "date" or "time"), with an example of each way of
// writing it in `labels`. "Hidden" is not offered for the only part left.
SettingsRow {
    id: choice
    property string part: ""
    property var labels: ({})
    SettingsCombo {
        objectName: "clock-" + choice.part
        options: Object.keys(ClockFormat.choices[choice.part])
            .filter(value => value !== "none" || ClockFormat.choose(AppearanceSettings.snapshot, choice.part, value))
            .map(value => ({value: value, label: value === "none" ? Language.tr("No mostrar", "Hidden") : choice.labels[value]}))
        value: ClockFormat.chosen(AppearanceSettings.snapshot, choice.part)
        onPicked: v => AppearanceSettings.setClockChoice(choice.part, v)
    }
}
