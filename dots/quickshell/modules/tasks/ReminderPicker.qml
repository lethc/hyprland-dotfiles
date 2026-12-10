pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../widgets"
import "../../services/TickTickReminders.js" as Reminders

// Inline reminder choices, like TickTick's own picker: several presets can be
// checked at once, plus a custom offset and the "constant reminder" switch.
// Offsets are minutes relative to the start (all-day: to local midnight).
ColumnLayout {
    id: picker
    property bool allDay: false
    property var offsets: []
    property bool sticky: false
    signal done
    // Keyboard: rows are the options, then the constant-reminder switch.
    // The focused chip forwards Up/Down/Space/Enter here (see CalendarTaskSheet).
    property bool keyboardActive: false
    readonly property bool editingCustom: custom.input.activeFocus
    property int currentIndex: 0
    readonly property int rowCount: options.length + 1
    function move(step) {
        currentIndex = Math.max(0, Math.min(rowCount - 1, currentIndex + step));
    }
    function activateCurrent() {
        if (currentIndex < options.length)
            toggle(options[currentIndex]);
        else
            sticky = !sticky;
    }
    onOptionsChanged: currentIndex = Math.min(currentIndex, rowCount - 1)
    // Offsets mean different things for timed and all-day tasks.
    onAllDayChanged: offsets = []

    readonly property var presets: allDay ? [540, -900] : [0, -5, -30, -60, -1440]
    readonly property var options: presets.concat(offsets.filter(o => !presets.includes(o))).sort((a, b) => b - a)
    readonly property string summary: offsets.length
        ? offsets.slice().sort((a, b) => b - a).map(o => Reminders.describe(o, allDay, Language.english)).join(", ")
        : Language.tr("Sin recordatorio", "No reminder")

    function toggle(offset) {
        offsets = offsets.includes(offset) ? offsets.filter(o => o !== offset) : offsets.concat([offset]);
    }
    function addCustom() {
        const value = Reminders.parseCustom(custom.text);
        custom.invalid = value === null;
        if (value === null)
            return;
        if (!offsets.includes(value))
            offsets = offsets.concat([value]);
        custom.text = "";
    }

    spacing: 2

    Repeater {
        model: picker.options
        Rectangle {
            id: option
            required property int modelData
            required property int index
            readonly property bool current: picker.keyboardActive && picker.currentIndex === index
            readonly property bool checked: picker.offsets.includes(modelData)
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            radius: Appearance.controlRadius
            color: option.current ? Appearance.selection : optionMouse.containsMouse ? Appearance.hover : "transparent"
            border.width: option.current ? 1 : 0
            border.color: Theme.accent
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8
                Text {
                    text: option.checked ? "check_box" : "check_box_outline_blank"
                    color: option.checked ? Theme.accent : Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                    font.variableAxes: ({"FILL": option.checked ? 1 : 0})
                }
                Text {
                    Layout.fillWidth: true
                    text: Reminders.describe(option.modelData, picker.allDay, Language.english)
                    color: Theme.text
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
            }
            MouseArea {
                id: optionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: picker.toggle(option.modelData)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 2
        visible: !picker.allDay
        spacing: 6
        TaskField {
            id: custom
            Layout.fillWidth: true
            implicitHeight: 28
            pixelSize: 12
            placeholder: Language.tr("Personalizado: 10m, 2h o 1d antes", "Custom: 10m, 2h or 1d before")
            onAccepted: picker.addCustom()
            onEscaped: picker.done()
            onTextChanged: invalid = false
        }
        DesktopButton {
            text: Language.tr("Añadir", "Add")
            onClicked: picker.addCustom()
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        implicitHeight: stickyRow.implicitHeight + 8
        radius: Appearance.controlRadius
        readonly property bool current: picker.keyboardActive && picker.currentIndex === picker.options.length
        color: current ? Appearance.selection : "transparent"
        border.width: current ? 1 : 0
        border.color: Theme.accent
    RowLayout {
        id: stickyRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 8
        anchors.rightMargin: 4
        spacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: Language.tr("Recordatorio constante", "Constant reminder")
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            Text {
                Layout.fillWidth: true
                text: Language.tr("La notificación queda en pantalla hasta que la atiendas", "The notification stays until you act on it")
                color: Theme.muted
                wrapMode: Text.Wrap
                font.family: Appearance.uiFont
                font.pixelSize: 10
            }
        }
        DesktopSwitch {
            checked: picker.sticky
            focusPolicy: Qt.NoFocus
            onToggled: {
                picker.sticky = checked;
                checked = Qt.binding(() => picker.sticky);  // keyboard can toggle it too
            }
        }
    }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 6
        DesktopButton {
            text: Language.tr("Limpiar", "Clear")
            flat: true
            onClicked: { picker.offsets = []; picker.sticky = false; }
        }
        Item { Layout.fillWidth: true }
        DesktopButton {
            text: "OK"
            primary: true
            onClicked: picker.done()
        }
    }
}
