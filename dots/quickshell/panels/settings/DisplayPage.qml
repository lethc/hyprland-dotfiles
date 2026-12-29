pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"

// Resolution, refresh rate, scale and rotation for each monitor, plus its
// brightness and the night light. A display change applies at once and reverts after 15 seconds
// unless the user keeps it.
SettingsPage {
    id: page
    property var sunset: null
    // BrightnessState: the light of each screen.
    property var light: null
    signal profilesRequested
    readonly property bool canChange: HyprSettings.ready && !HyprSettings.pendingMonitor && !DesktopProfiles.busy
    property string selected: HyprSettings.monitors[0]?.name || ""
    readonly property var monitor: HyprSettings.monitors.find(m => m.name === selected) || null
    readonly property string currentResolution: monitor ? monitor.width + "x" + monitor.height : ""
    readonly property var resolutions: monitor ? [...new Set(monitor.modes.map(m => m.split("@")[0]))] : []
    readonly property var rates: monitor ? monitor.modes.filter(m => m.startsWith(currentResolution + "@")).map(m => m.split("@")[1]) : []
    Component.onCompleted: {
        HyprSettings.refresh();
        light?.refresh();
    }

    Connections {
        target: DesktopProfiles
        function onStatusChanged() {
            if (DesktopProfiles.status === "apply")
                HyprSettings.refresh();
        }
    }
    SettingsLink {
        width: parent.width
        symbol: "monitor_weight"
        title: Language.tr("Perfiles de escritorio", "Desktop profiles")
        detail: Language.tr("Guardar y recuperar distribuciones de pantallas", "Save and restore display arrangements")
        onClicked: page.profilesRequested()
    }

    Flow {
        visible: HyprSettings.monitors.length > 1
        width: parent.width
        spacing: 8
        Repeater {
            model: HyprSettings.monitors
            ChoiceChip {
                required property var modelData
                objectName: "display-monitor-" + modelData.name
                text: modelData.name + (modelData.description ? " · " + modelData.description.split(" ").slice(0, 2).join(" ") : "")
                chosen: page.selected === modelData.name
                onClicked: page.selected = modelData.name
            }
        }
    }
    Rectangle {
        objectName: "display-confirm"
        visible: !!HyprSettings.pendingMonitor
        width: parent.width
        height: 58
        radius: DesktopStyle.i3 ? 0 : 10
        color: Theme.alpha(Theme.accent, .16)
        Text {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - keep.width - revert.width - 40
            wrapMode: Text.WordWrap
            text: Language.tr("¿Mantener esta configuración? Se revertirá en ", "Keep these display settings? Reverting in ") + HyprSettings.revertSeconds + " s"
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        DesktopButton {
            id: revert
            anchors.right: keep.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Revertir", "Revert")
            onClicked: HyprSettings.revertMonitor()
        }
        DesktopButton {
            id: keep
            objectName: "display-keep"
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: Language.tr("Mantener", "Keep")
            primary: true
            onClicked: HyprSettings.keepMonitor()
        }
    }
    SettingsGroup {
        title: Language.tr("Pantalla y distribución", "Display and layout")
        visible: !!page.monitor
        SettingsRow {
            title: Language.tr("Resolución", "Resolution")
            SettingsCombo {
                objectName: "display-resolution"
                enabled: page.canChange
                options: page.resolutions.map(r => ({value: r, label: r.replace("x", " × ")}))
                value: page.currentResolution
                onPicked: v => {
                    const rate = page.monitor.modes.find(m => m.startsWith(v + "@"));
                    HyprSettings.changeMonitor(page.selected, {mode: rate || v});
                }
            }
        }
        SettingsRow {
            title: Language.tr("Frecuencia de actualización", "Refresh rate")
            SettingsCombo {
                objectName: "display-rate"
                enabled: page.canChange
                options: page.rates.map(r => ({value: r, label: Number(r).toFixed(2).replace(/\.?0+$/, "") + " Hz"}))
                value: page.rates.reduce((best, r) => Math.abs(Number(r) - (page.monitor?.refreshRate || 0)) < Math.abs(Number(best) - (page.monitor?.refreshRate || 0)) ? r : best, page.rates[0] || "")
                onPicked: v => HyprSettings.changeMonitor(page.selected, {mode: page.currentResolution + "@" + v})
            }
        }
        SettingsRow {
            title: Language.tr("Escala", "Scale")
            SettingsCombo {
                objectName: "display-scale"
                enabled: page.canChange
                options: [1, 1.25, 1.5, 1.75, 2].map(s => ({value: s, label: Math.round(s * 100) + " %"}))
                value: page.monitor?.scale
                onPicked: v => HyprSettings.changeMonitor(page.selected, {scale: v})
            }
        }
        SettingsRow {
            title: Language.tr("Rotación", "Rotation")
            SettingsCombo {
                objectName: "display-rotation"
                enabled: page.canChange
                options: [
                    {value: 0, label: Language.tr("Normal", "Standard")},
                    {value: 1, label: "90°"},
                    {value: 2, label: "180°"},
                    {value: 3, label: "270°"}
                ]
                value: page.monitor?.transform
                onPicked: v => HyprSettings.changeMonitor(page.selected, {transform: v})
            }
        }
        SettingsRow {
            visible: !!HyprSettings.saved.monitors?.[page.selected]
            title: Language.tr("Valores guardados para esta pantalla", "Saved values for this display")
            detail: Language.tr("Al restaurar, Hyprland usará monitor.lua en el próximo inicio", "After restoring, Hyprland uses monitor.lua on the next start")
            DesktopButton {
                anchors.verticalCenter: parent.verticalCenter
                text: Language.tr("Restaurar", "Restore")
                onClicked: HyprSettings.resetMonitor(page.selected)
            }
        }
    }
    SettingsGroup {
        visible: !!page.light && page.light.names.length > 0
        title: Language.tr("Brillo", "Brightness")
        Repeater {
            model: page.light?.names ?? []
            SettingsRow {
                id: screenRow
                required property string modelData
                readonly property bool own: page.light.own(modelData)
                readonly property bool ready: page.light.ready(modelData)
                title: page.light.builtin(modelData) ? Language.tr("Pantalla del portátil", "Laptop display") : modelData
                detail: own ? "" : ready ? Language.tr("No permite cambiar su luz desde aquí: usa «Oscurecer la imagen»", "Its light cannot be changed from here: use “Darken the image”") : Language.tr("Consultando…", "Checking…")
                SettingsSlider {
                    objectName: "display-light-" + screenRow.modelData
                    anchors.verticalCenter: parent.verticalCenter
                    visible: screenRow.own
                    from: 5
                    to: 100
                    stepSize: 5
                    value: page.light.level(screenRow.modelData)
                    text: page.light.level(screenRow.modelData) + " %"
                    onCommitted: v => page.light.change(screenRow.modelData, v)
                }
            }
        }
    }
    SettingsGroup {
        visible: !!page.sunset
        title: Language.tr("Comodidad visual", "Eye comfort")
        SettingsRow {
            title: Language.tr("Luz nocturna", "Night light")
            detail: Language.tr("Colores más cálidos para reducir la luz azul", "Warmer colours to reduce blue light")
            DesktopSwitch {
                objectName: "display-night-light"
                anchors.verticalCenter: parent.verticalCenter
                checked: !!page.sunset && page.sunset.enabled
                enabled: !!page.sunset && !page.sunset.busy
                onToggled: page.sunset.request("toggle")
            }
        }
        SettingsRow {
            title: Language.tr("Oscurecer la imagen", "Darken the image")
            detail: Language.tr("En todas las pantallas a la vez y sin cambiar su luz, para bajar más que el brillo", "On every screen at once and without changing its light, to go lower than the brightness")
            SettingsSlider {
                anchors.verticalCenter: parent.verticalCenter
                from: 10
                to: 100
                stepSize: 5
                value: page.sunset ? page.sunset.brightness : 100
                text: (page.sunset ? page.sunset.brightness : 100) + " %"
                onCommitted: v => page.sunset.setBrightness(v)
            }
        }
    }
}
