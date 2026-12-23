pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu
    required property var barWindow
    property real positionX: 0
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 240
    implicitHeight: Math.min(content.implicitHeight + 16, barWindow.screen.height - barWindow.height - 24)
    color: "transparent"
    visible: false
    signal settingsRequested
    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent; legacyRadius: 12; focus: true
        Keys.onEscapePressed: menu.visible = false
        Flickable {
            anchors.fill: parent; anchors.margins: 8
            contentHeight: content.implicitHeight
            clip: true; boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { width: 4; policy: ScrollBar.AsNeeded }
            Column {
                id: content
                width: parent.width; spacing: 2
                // What changes from one day to the next; the rest of the format is in Settings.
                Repeater {
                    model: [
                        {key:"clockShowSeconds", label:Language.tr("Mostrar segundos", "Show seconds")},
                        {key:"clock24Hour", label:Language.tr("Hora de 24 horas", "24-hour time")},
                        {key:"", label:Language.tr("Más opciones del reloj…", "More clock options…")}
                    ]
                    Rectangle {
                        id: option
                        required property var modelData
                        readonly property bool link: modelData.key === ""
                        readonly property bool chosen: !link && !!AppearanceSettings.clock[modelData.key]
                        objectName: link ? "clock-more" : "clock-option-" + modelData.key
                        width: content.width; height: 26; radius: DesktopStyle.i3 ? 0 : 5
                        color: Appearance.menuFill(mouse.containsMouse || activeFocus, mouse.containsMouse || activeFocus ? Appearance.hover : "transparent")
                        enabled: link || AppearanceSettings.ready && AppearanceSettings.clock.clockShowTime
                        opacity: enabled ? 1 : .45
                        activeFocusOnTab: enabled
                        Accessible.name: modelData.label
                        Accessible.role: link ? Accessible.Button : Accessible.CheckBox
                        Accessible.checked: chosen
                        Accessible.onPressAction: choose()
                        function choose() {
                            if (!enabled) return;
                            if (link) { menu.visible = false; menu.settingsRequested(); }
                            else AppearanceSettings.setClockOption(modelData.key, !chosen);
                        }
                        Keys.onReturnPressed: choose()
                        Keys.onSpacePressed: choose()
                        Text {
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            text: option.link ? "tune" : "check"; visible: option.link || option.chosen
                            color:Appearance.menuInk(mouse.containsMouse || option.activeFocus, Theme.text); font.family:"Material Symbols Rounded"; font.pixelSize:15
                        }
                        Text {
                            x:30; anchors.verticalCenter:parent.verticalCenter
                            text:option.modelData.label
                            color:Appearance.menuInk(mouse.containsMouse || option.activeFocus, Theme.text); font.family:Appearance.uiFont; font.pixelSize:12
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill:parent; hoverEnabled:true; cursorShape:Qt.PointingHandCursor
                            onClicked: option.choose()
                        }
                    }
                }
                Text {
                    width: parent.width; visible: !!AppearanceSettings.error
                    text: Language.t(AppearanceSettings.error); color: Theme.red; wrapMode: Text.Wrap
                    font.family:Appearance.uiFont; font.pixelSize:11
                }
            }
        }
    }
}
