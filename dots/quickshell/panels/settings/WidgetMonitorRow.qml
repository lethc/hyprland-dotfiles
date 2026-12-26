pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/DesktopOutputs.js" as Outputs

// Where a desktop widget is shown: one monitor or all of them. Without
// `widget` it is the general choice, which the other widgets can follow.
SettingsRow {
    id: row
    property var desktopFiles: null
    property string widget: ""
    readonly property var names: desktopFiles?.monitorNames ?? []
    function nameOf(choice) { return choice === Outputs.ALL ? Language.tr("Todos los monitores", "All monitors") : choice; }
    SettingsCombo {
        objectName: "widget-monitor-" + (row.widget || "all")
        options: (row.widget ? [{value: "", label: Language.tr("Igual que el general", "Same as the general one")}] : [])
            .concat([Outputs.ALL].concat(row.names).map(name => ({value: name, label: row.nameOf(name)})))
        value: !row.desktopFiles ? "" : row.widget ? row.desktopFiles.widgetMonitor(row.widget) : row.desktopFiles.monitorChoice
        onPicked: v => row.widget ? row.desktopFiles.setWidgetMonitor(row.widget, v) : row.desktopFiles.setMonitor(v)
    }
}
