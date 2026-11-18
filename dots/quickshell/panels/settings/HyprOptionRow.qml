pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"

// A SettingsRow bound to one option of config/hypr-options.json: a switch,
// slider or drop-down, plus a restore button once the user changed it.
SettingsRow {
    id: row
    required property string key
    readonly property var option: HyprSettings.option(key)
    readonly property var value: HyprSettings.value(key)
    readonly property bool english: Language.english
    function label(pair) {
        return pair && typeof pair !== "string" ? String(pair[english ? 1 : 0] ?? pair[0] ?? "") : pair || "";
    }
    function format(v) {
        if (!option || typeof v !== "number")
            return "";
        switch (option.unit) {
        case "%": return Math.round(v * 100) + " %";
        case "px": return v + " px";
        case "ms": return v + " ms";
        case "s": return v === 0 ? Language.tr("Nunca", "Never") : v + " s";
        case "/s": return v + "/s";
        case "×": return v.toFixed(1) + "×";
        }
        return option.type === "float" ? v.toFixed(1) : String(v);
    }
    objectName: "hypr-option-" + key
    visible: HyprSettings.supported(key)
    title: label(option?.label)
    detail: label(option?.detail)

    DesktopButton {
        objectName: "hypr-reset-" + row.key
        anchors.verticalCenter: parent.verticalCenter
        visible: HyprSettings.changed(row.key)
        width: 28
        height: 28
        leftPadding: 0
        rightPadding: 0
        flat: true
        text: "restart_alt"
        font.family: "Material Symbols Rounded"
        font.pixelSize: 18
        onClicked: HyprSettings.reset(row.key)
        Accessible.name: Language.tr("Restaurar valor predeterminado", "Restore default")
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: Language.tr("Restaurar valor predeterminado", "Restore default")
    }
    DesktopSwitch {
        objectName: "hypr-switch-" + row.key
        anchors.verticalCenter: parent.verticalCenter
        visible: row.option?.type === "bool"
        checked: row.value === true
        enabled: HyprSettings.ready
        onToggled: HyprSettings.set(row.key, checked)
        Accessible.name: row.title
    }
    SettingsSlider {
        objectName: "hypr-slider-" + row.key
        anchors.verticalCenter: parent.verticalCenter
        visible: row.option?.type === "int" || row.option?.type === "float"
        enabled: HyprSettings.ready
        from: row.option?.min ?? 0
        to: row.option?.max ?? 1
        stepSize: row.option?.step ?? 1
        value: typeof row.value === "number" ? row.value : 0
        text: row.format(row.value)
        onCommitted: v => HyprSettings.set(row.key, row.option.type === "int" ? Math.round(v) : Math.round(v * 1000) / 1000)
    }
    SettingsCombo {
        objectName: "hypr-choice-" + row.key
        anchors.verticalCenter: parent.verticalCenter
        visible: row.option?.type === "choice"
        enabled: HyprSettings.ready
        options: visible ? row.option.options.map(o => ({value: o.value, label: row.label(o.label)})) : []
        value: row.value
        onPicked: v => HyprSettings.set(row.key, v)
        Accessible.name: row.title
    }
}
