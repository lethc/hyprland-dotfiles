pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/StageLogic.js" as Stage

SettingsPage {
    id: page
    // The monitors there are; the tests give their own.
    property var screens: Quickshell.screens
    SettingsGroup {
        title: Language.tr("Tira de espacios", "Workspace strip")
        SettingsRow {
            title: Language.tr("Mostrar la tira", "Show the strip")
            detail: Language.tr("Haz clic en una miniatura para ir a ese espacio, o suelta una ventana sobre ella para enviarla. También con Super + Ctrl + E", "Click a thumbnail to go to that workspace, or drop a window on it to send it there. Also with Super + Ctrl + E")
            DesktopSwitch {
                objectName: "stage-enabled"
                anchors.verticalCenter: parent.verticalCenter
                enabled: AppearanceSettings.ready
                checked: AppearanceSettings.stageEnabled
                onToggled: {
                    AppearanceSettings.setStageEnabled(checked);
                    // The shortcut and the control change it too.
                    checked = Qt.binding(() => AppearanceSettings.stageEnabled);
                }
                Accessible.name: Language.tr("Mostrar la tira", "Show the strip")
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Monitores", "Monitors")
        detail: Language.tr("Fija reserva su sitio y las ventanas se ajustan. Oculta aparece al llevar el puntero, o una ventana, al borde", "Fixed has its own room and the windows make way for it. Hidden appears when the pointer, or a window, reaches the edge")
        Repeater {
            model: page.screens
            SettingsRow {
                id: entry
                required property var modelData
                title: modelData.name
                detail: modelData.width + " × " + modelData.height
                SettingsCombo {
                    objectName: "stage-mode-" + entry.modelData.name
                    enabled: AppearanceSettings.ready && AppearanceSettings.stageEnabled
                    options: [
                        {value: "fixed", label: Language.tr("Fija", "Fixed")},
                        {value: "auto", label: Language.tr("Oculta hasta el borde", "Hidden until the edge")},
                        {value: "off", label: Language.tr("Sin tira", "No strip")}
                    ]
                    value: Stage.mode(AppearanceSettings.stageModes, entry.modelData.name, entry.modelData.width)
                    onPicked: v => AppearanceSettings.setStageMode(entry.modelData.name, v)
                }
            }
        }
    }
}
