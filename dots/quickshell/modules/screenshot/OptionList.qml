pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// A short list of options that opens over or under its button.
Rectangle {
    id: list
    property var options: []
    property string current: ""
    property bool upwards: false
    signal picked(string id)
    y: upwards ? -height - 8 : parent.height + 8
    z: 10
    width: Math.max(parent.width, column.implicitWidth + 10)
    height: column.implicitHeight + 10
    radius: DesktopStyle.i3 ? 0 : 10
    color: Theme.alpha(Theme.background, .98)
    border.width: DesktopStyle.i3 ? 1 : 0
    border.color: Theme.border
    SurfaceEdge {
        anchors.fill: parent
        radius: list.radius
        visible: !DesktopStyle.i3
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
    }
    Column {
        id: column
        x: 5
        y: 5
        Repeater {
            model: list.options
            Rectangle {
                id: option
                required property var modelData
                readonly property bool chosen: modelData.id === list.current
                implicitWidth: name.implicitWidth + (modelData.icon ? 62 : 44)
                width: list.width - 10
                height: 28
                radius: DesktopStyle.i3 ? 0 : 6
                opacity: modelData.disabled ? .4 : 1
                color: !modelData.disabled && optionArea.containsMouse ? Appearance.uiHover : chosen ? Appearance.uiSelection : "transparent"
                Accessible.role: Accessible.MenuItem
                Accessible.name: modelData.label
                Text {
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!option.modelData.icon
                    text: option.modelData.icon || ""
                    color: option.chosen ? Appearance.uiAccent : Appearance.uiText
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 17
                }
                Text {
                    id: name
                    x: option.modelData.icon ? 34 : 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: option.modelData.label
                    color: option.chosen ? Appearance.uiAccent : Appearance.uiText
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    text: option.modelData.key || ""
                    color: Appearance.uiMuted
                    font.family: Appearance.uiFont
                    font.pixelSize: 10
                }
                MouseArea {
                    id: optionArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !option.modelData.disabled
                    onClicked: list.picked(option.modelData.id)
                }
            }
        }
    }
}
