pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu
    required property var barWindow
    property real positionX: 8
    anchor.window: barWindow
    anchor.rect.x: Math.max(6, Math.min(positionX, barWindow.width - implicitWidth - 6))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 246
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    visible: false
    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12
        focus: true
        Keys.onEscapePressed: menu.visible = false
        Column {
            id: content
            x: 6; y: 6; width: parent.width - 12; spacing: 2
            Text {
                text: Language.tr("Indicadores del sistema", "System indicators")
                color: Theme.muted
                width: parent.width; height: 24; leftPadding: 8
                font.family: Appearance.uiFont; font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [{mode: "compact", label: Language.tr("Nombre y porcentaje", "Name and percentage")},
                        {mode: "rings", label: Language.tr("Anillos e iconos", "Rings and icons")},
                        {mode: "grouped", label: Language.tr("Barra compacta", "Compact bar")}]
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool selected: AppearanceSettings.systemStatsMode === modelData.mode
                    width: content.width; height: 26; radius: DesktopStyle.i3 ? 0 : 4
                    color: Appearance.menuFill(mouse.containsMouse || activeFocus, mouse.containsMouse || activeFocus ? Appearance.hover : "transparent")
                    enabled: AppearanceSettings.ready
                    opacity: enabled ? 1 : 0.5
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: mouse.choose()
                    Keys.onSpacePressed: mouse.choose()
                    Keys.onReturnPressed: mouse.choose()
                    Text {
                        x: 5; anchors.verticalCenter: parent.verticalCenter
                        text: "check"; visible: row.selected
                        color: Appearance.menuInk(mouse.containsMouse || row.activeFocus, Theme.text)
                        font.family: "Material Symbols Rounded"; font.pixelSize: 15
                    }
                    Text {
                        x: 28; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label
                        color: Appearance.menuInk(mouse.containsMouse || row.activeFocus, Theme.text)
                        font.family: Appearance.uiFont; font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function choose() {
                            if (!AppearanceSettings.ready) return;
                            AppearanceSettings.setSystemStatsMode(row.modelData.mode);
                            if (!AppearanceSettings.error) menu.visible = false;
                        }
                        onClicked: choose()
                    }
                }
            }
            Text {
                width: parent.width
                visible: !!AppearanceSettings.error
                text: Language.t(AppearanceSettings.error)
                wrapMode: Text.Wrap
                color: Theme.red
                font.family: Appearance.uiFont; font.pixelSize: 11
            }
        }
    }
}
