pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// One habit of a calendar day. Its square mark keeps it apart from tasks.
Rectangle {
    id: line

    required property var habit
    property string detail: ""
    property bool future: false
    // The row the list's arrow keys are on.
    property bool highlighted: false
    signal toggled

    height: 40
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 10)
    color: Appearance.control
    border.width: highlighted ? 2 : 0
    border.color: Theme.text

    Rectangle {
        id: mark
        objectName: "agenda-checkin"
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        radius: DesktopStyle.i3 ? 0 : 5
        color: line.habit.done ? Theme.accent : markMouse.containsMouse ? Theme.alpha(Theme.accent, .25) : "transparent"
        border.width: line.habit.done ? 0 : 2
        border.color: Theme.accent
        opacity: line.future ? .35 : 1
        Accessible.role: Accessible.CheckBox
        Accessible.name: line.habit.name
        Accessible.checked: line.habit.done
        Text {
            anchors.centerIn: parent
            visible: line.habit.done || markMouse.containsMouse
            text: line.habit.numeric && !line.habit.done ? "add" : "check"
            color: line.habit.done ? Theme.onAccent : Theme.text
            font.family: "Material Symbols Rounded"
            font.pixelSize: 13
        }
        MouseArea {
            id: markMouse
            anchors.fill: parent
            anchors.margins: -6
            enabled: !line.future
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: line.toggled()
        }
    }
    Column {
        x: 38
        width: parent.width - x - 10
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            text: line.habit.name
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        Text {
            width: parent.width
            text: line.detail
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 10
        }
    }
}
