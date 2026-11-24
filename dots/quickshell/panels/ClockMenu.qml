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
    implicitWidth: 292
    implicitHeight: Math.min(content.implicitHeight + 16, barWindow.screen.height - barWindow.height - 24)
    color: "transparent"
    visible: false
    readonly property var sections: [
        {title: Language.tr("Mostrar en la fecha", "Show in the clock"), options: [
            {key:"clockShowWeekday", label:Language.tr("Día de la semana", "Day of the week")},
            {key:"clockShowDate", label:Language.tr("Día y mes", "Day and month")},
            {key:"clockShowYear", label:Language.tr("Año", "Year")},
            {key:"clockShowTime", label:Language.tr("Hora", "Time")},
            {key:"clockShowSeconds", label:Language.tr("Segundos", "Seconds")},
            {key:"clockShowPeriod", label:"AM / PM"}]},
        {title: Language.tr("Formato", "Format"), options: [
            {key:"clockWeekdayStyle", value:"long", label:Language.tr("Nombre del día completo", "Full weekday name")},
            {key:"clockWeekdayStyle", value:"short", label:Language.tr("Día abreviado", "Abbreviated weekday")},
            {key:"clockDateFormat", value:"text", label:Language.tr("Día y mes en texto", "Day and month as text")},
            {key:"clockDateFormat", value:"dmy", label:Language.tr("Día / mes", "Day / month")},
            {key:"clockDateFormat", value:"mdy", label:Language.tr("Mes / día", "Month / day")},
            {key:"clock24Hour", label:Language.tr("Hora de 24 horas", "24-hour time")}]},
        {title: Language.tr("Posición de la hora", "Time position"), options: [
            {key:"clockOrder", value:"date-time", label:Language.tr("Después de la fecha", "After the date")},
            {key:"clockOrder", value:"time-date", label:Language.tr("Antes de la fecha", "Before the date")}]}]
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
                width: parent.width; spacing: 4
                Repeater {
                    model: menu.sections
                    Column {
                        id: section
                        required property var modelData
                        width: content.width; spacing: 2
                        Text {
                            width: parent.width; height: 26; leftPadding: 8
                            text: section.modelData.title
                            color: Theme.muted; verticalAlignment: Text.AlignVCenter
                            font.family: Appearance.uiFont; font.pixelSize: 11
                        }
                        Repeater {
                            model: section.modelData.options
                            Rectangle {
                                id: option
                                required property var modelData
                                objectName: "clock-option-" + modelData.key + (modelData.value === undefined ? "" : "-" + modelData.value)
                                readonly property var current: AppearanceSettings.clock[modelData.key]
                                readonly property bool chosen: modelData.value === undefined ? !!current : current === modelData.value
                                width: section.width; height: 26; radius: DesktopStyle.i3 ? 0 : 5
                                color: Appearance.menuFill(mouse.containsMouse || activeFocus, mouse.containsMouse || activeFocus ? Appearance.hover : "transparent")
                                enabled: AppearanceSettings.ready
                                    && (!(modelData.key === "clockShowYear") || AppearanceSettings.clock.clockShowDate)
                                    && (!["clockShowSeconds","clock24Hour","clockShowPeriod"].includes(modelData.key) || AppearanceSettings.clock.clockShowTime)
                                    && (modelData.key !== "clockShowPeriod" || !AppearanceSettings.clock.clock24Hour)
                                    && (!["clockShowWeekday","clockShowDate","clockShowTime"].includes(modelData.key) || !current || ["clockShowWeekday","clockShowDate","clockShowTime"].filter(key => AppearanceSettings.clock[key]).length > 1)
                                opacity: enabled ? 1 : .45
                                activeFocusOnTab: enabled
                                Accessible.name: modelData.label
                                Accessible.role: modelData.value === undefined ? Accessible.CheckBox : Accessible.RadioButton
                                Accessible.checked: chosen
                                Accessible.onPressAction: choose()
                                function choose() {
                                    if (enabled) AppearanceSettings.setClockOption(modelData.key, modelData.value === undefined ? !current : modelData.value);
                                }
                                Keys.onReturnPressed: choose()
                                Keys.onSpacePressed: choose()
                                Text {
                                    x: 6; anchors.verticalCenter: parent.verticalCenter
                                    text:"check"; visible: option.chosen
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
