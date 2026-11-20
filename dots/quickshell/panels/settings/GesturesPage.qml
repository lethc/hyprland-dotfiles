pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

SettingsPage {
    id: page
    readonly property var slots: [
        ["three_horizontal", "Tres dedos a izquierda/derecha", "Three fingers left/right", "workspace"],
        ["three_up", "Tres dedos hacia arriba", "Three fingers up", "windows"],
        ["three_down", "Tres dedos hacia abajo", "Three fingers down", "search"],
        ["four_up", "Cuatro dedos hacia arriba", "Four fingers up", "snap"],
        ["four_down", "Cuatro dedos hacia abajo", "Four fingers down", "minimize"],
        ["four_pinch", "Pellizco con cuatro dedos", "Four-finger pinch in", "center"],
        ["super_left", "Super + tres dedos a la izquierda", "Super + three fingers left", "focus_left"],
        ["super_right", "Super + tres dedos a la derecha", "Super + three fingers right", "focus_right"]
    ]
    readonly property var actions: [
        ["workspace", "Cambiar de workspace", "Switch workspace"],
        ["windows", "Ventanas y espacios", "Windows and workspaces"],
        ["search", "Buscador universal", "Universal search"],
        ["clipboard", "Portapapeles", "Clipboard"],
        ["settings", "Ajustes rápidos", "Quick settings"],
        ["ticktick", "Tareas de hoy", "Today's tasks"],
        ["snap", "Snap Completa", "Full Snap"],
        ["minimize", "Minimizar al dock", "Minimise to dock"],
        ["center", "Centrar al 80 %", "Centre at 80%"],
        ["focus_left", "Enfocar a la izquierda", "Focus left"],
        ["focus_right", "Enfocar a la derecha", "Focus right"],
        ["disabled", "Desactivado", "Disabled"]
    ]

    Component.onCompleted: HyprSettings.refresh()

    Text {
        visible: text !== ""
        width: parent.width
        text: HyprSettings.error
        color: Theme.red
        wrapMode: Text.WordWrap
        font.family: "Google Sans Flex"
        font.pixelSize: 12
    }
    SettingsGroup {
        width: parent.width
        title: Language.tr("Deslizamiento entre workspaces", "Workspace swiping")
        HyprOptionRow { key: "gestures.workspace_swipe_invert" }
        HyprOptionRow { key: "gestures.workspace_swipe_distance" }
        HyprOptionRow { key: "gestures.workspace_swipe_cancel_ratio" }
    }
    SettingsGroup {
        width: parent.width
        title: Language.tr("Acciones del trackpad", "Trackpad actions")
        Repeater {
            model: page.slots
            SettingsRow {
                id: row
                required property var modelData
                readonly property string gesture: modelData[0]
                title: Language.tr(modelData[1], modelData[2])
                SettingsCombo {
                    objectName: "gesture-action-" + row.gesture
                    width: Math.min(200, Math.max(136, row.width * .44))
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: HyprSettings.ready && !HyprSettings.gestureBusy
                    Accessible.name: row.title
                    options: page.actions.filter(action => action[0] !== "workspace" || row.gesture === "three_horizontal")
                        .map(action => ({value: action[0], label: Language.tr(action[1], action[2])}))
                    value: HyprSettings.saved.gestureActions?.[row.gesture] ?? row.modelData[3]
                    onPicked: choice => HyprSettings.setGesture(row.gesture, choice, row.modelData[3])
                }
            }
        }
    }
}
