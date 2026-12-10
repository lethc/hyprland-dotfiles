pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// Single-line themed input used by the calendar's task forms.
Rectangle {
    id: field
    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property int pixelSize: 13
    property bool invalid: false
    // Tab / Shift+Tab targets (usually another field's `input` or a button).
    property Item nextItem: null
    property Item previousItem: null
    signal accepted
    signal escaped
    signal downPressed

    implicitHeight: 30
    radius: Appearance.controlRadius
    color: Appearance.control
    border.width: 1
    border.color: invalid ? Theme.red : input.activeFocus ? Theme.accent : "transparent"

    function forceActiveFocus() { input.forceActiveFocus(); }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        selectionColor: Appearance.selection
        selectedTextColor: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: field.pixelSize
        clip: true
        selectByMouse: true
        onAccepted: field.accepted()
        KeyNavigation.tab: field.nextItem
        KeyNavigation.backtab: field.previousItem
        Keys.onEscapePressed: event => { field.escaped(); event.accepted = true; }
        Keys.onDownPressed: field.downPressed()
    }
    Text {
        anchors.fill: input
        verticalAlignment: Text.AlignVCenter
        text: field.placeholder
        visible: !input.text && !input.preeditText
        color: Theme.muted
        font: input.font
        elide: Text.ElideRight
    }
}
