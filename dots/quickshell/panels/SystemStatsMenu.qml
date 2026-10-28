pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

PopupWindow {
    id: menu
    required property var barWindow
    property real positionX: 8
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: barWindow.height + 6
    implicitWidth: 264
    implicitHeight: content.implicitHeight + 24
    color: "transparent"
    grabFocus: true
    visible: false
    GlassSurface {
        anchors.fill: parent
        radius: 16
        border.width: 0
        focus: true
        Keys.onEscapePressed: menu.visible = false
        Column {
            id: content
            x: 12; y: 12; width: parent.width - 24; spacing: 6
            Text {
                text: Language.tr("Indicadores del sistema", "System indicators")
                color: Theme.muted
                font.family: "Google Sans Flex"; font.pixelSize: 12
                bottomPadding: 6
            }
            Repeater {
                model: [{mode: "compact", label: Language.tr("Nombre y porcentaje", "Name and percentage")},
                        {mode: "rings", label: Language.tr("Anillos e iconos", "Rings and icons")}]
                ChoiceChip {
                    required property var modelData
                    width: content.width
                    text: modelData.label
                    chosen: AppearanceSettings.systemStatsMode === modelData.mode
                    enabled: AppearanceSettings.ready
                    onClicked: {
                        AppearanceSettings.setSystemStatsMode(modelData.mode);
                        if (!AppearanceSettings.error) menu.visible = false;
                    }
                }
            }
            Text {
                width: parent.width
                visible: !!AppearanceSettings.error
                text: Language.t(AppearanceSettings.error)
                wrapMode: Text.Wrap
                color: Theme.red
                font.family: "Google Sans Flex"; font.pixelSize: 11
            }
        }
    }
}
