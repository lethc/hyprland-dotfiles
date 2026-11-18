pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import "../../core"
import "../../widgets"

SettingsPage {
    id: page
    SettingsGroup {
        title: Language.tr("Dock", "Dock")
        SettingsRow {
            title: Language.tr("Mostrar el dock", "Show the dock")
            DesktopSwitch {
                objectName: "dock-enabled"
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                checked: DockConfig.enabled
                onToggled: DockConfig.update({enabled: checked})
            }
        }
        SettingsRow {
            visible: DockConfig.enabled
            title: Language.tr("Posición en la pantalla", "Position on screen")
            SettingsCombo {
                enabled: DockConfig.ready
                options: [{value: "bottom", label: Language.tr("Abajo", "Bottom")}, {value: "left", label: Language.tr("Izquierda", "Left")}, {value: "right", label: Language.tr("Derecha", "Right")}]
                value: DockConfig.position
                onPicked: v => DockConfig.setPosition(v)
            }
        }
        SettingsRow {
            visible: DockConfig.enabled
            title: Language.tr("Pantalla", "Display")
            SettingsCombo {
                enabled: DockConfig.ready
                options: [{value: "all", label: Language.tr("Todas", "All")}, {value: "focused", label: Language.tr("La enfocada", "Focused")}].concat(Hyprland.monitors.values.map(m => ({value: m.name, label: m.name})))
                value: DockConfig.monitor
                onPicked: v => DockConfig.update({monitor: v})
            }
        }
        SettingsRow {
            visible: DockConfig.enabled
            title: Language.tr("Ocultar automáticamente", "Auto-hide")
            detail: Language.tr("Aparece al llevar el puntero al borde", "Appears when the pointer reaches the edge")
            DesktopSwitch {
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                checked: DockConfig.autoHide
                onToggled: DockConfig.setAutoHide(checked)
            }
        }
    }
    SettingsGroup {
        visible: DockConfig.enabled
        title: Language.tr("Tamaño", "Size")
        SettingsRow {
            title: Language.tr("Tamaño de los iconos", "Icon size")
            SettingsSlider {
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                from: 24
                to: 80
                stepSize: 2
                value: DockConfig.iconSize
                text: DockConfig.iconSize + " px"
                onCommitted: v => DockConfig.update({iconSize: Math.round(v)})
            }
        }
        SettingsRow {
            title: Language.tr("Ampliar al pasar el puntero", "Magnify on hover")
            DesktopSwitch {
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                checked: DockConfig.magnificationEnabled
                onToggled: DockConfig.setMagnificationEnabled(checked)
            }
        }
        SettingsRow {
            visible: DockConfig.magnificationEnabled
            title: Language.tr("Ampliación", "Magnification")
            SettingsSlider {
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                from: 1.1
                to: 1.8
                stepSize: .05
                value: DockConfig.magnification
                text: DockConfig.magnification.toFixed(2) + "×"
                onCommitted: v => DockConfig.update({magnification: Math.round(v * 100) / 100})
            }
        }
        SettingsRow {
            title: Language.tr("Aplicaciones recientes", "Recent applications")
            SettingsSlider {
                anchors.verticalCenter: parent.verticalCenter
                enabled: DockConfig.ready
                from: 0
                to: 12
                stepSize: 1
                value: DockConfig.recentLimit
                text: DockConfig.recentLimit === 0 ? Language.tr("Ninguna", "None") : String(DockConfig.recentLimit)
                onCommitted: v => DockConfig.update({recentLimit: Math.round(v)})
            }
        }
    }
    Text {
        visible: DockConfig.error !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: DockConfig.error
        color: Theme.red
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
}
