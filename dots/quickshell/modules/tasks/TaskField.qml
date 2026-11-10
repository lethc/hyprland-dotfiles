pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// Single-line themed input used by the task panel.
Rectangle {
    id: field
    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property int pixelSize: 13
    property bool invalid: false
    signal accepted
    signal escaped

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
        font.family: "Google Sans Flex"
        font.pixelSize: field.pixelSize
        clip: true
        selectByMouse: true
        onAccepted: field.accepted()
        Keys.onEscapePressed: event => { field.escaped(); event.accepted = true; }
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
