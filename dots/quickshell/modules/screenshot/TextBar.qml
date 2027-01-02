pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// The font, the size and the colour of a text, next to its box.
BarPlate {
    id: bar
    property string family: ""
    property int size: 20
    property color colour: "red"
    property bool upwards: false
    signal familyPicked(string family)
    signal sizePicked(int size)
    signal coloursRequested
    signal done
    readonly property bool listOpen: fonts.active
    function closeList() {
        fonts.active = false;
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 150
        height: 26
        radius: DesktopStyle.i3 ? 0 : 7
        color: familyArea.containsMouse || fonts.active ? Appearance.uiHover : Appearance.control
        Accessible.role: Accessible.ComboBox
        Accessible.name: bar.family
        Text {
            x: 10
            width: parent.width - 34
            anchors.verticalCenter: parent.verticalCenter
            text: bar.family
            elide: Text.ElideRight
            color: Appearance.uiText
            font.family: bar.family
            font.pixelSize: 12
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: "keyboard_arrow_down"
            color: Appearance.uiMuted
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
        }
        MouseArea {
            id: familyArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fonts.active = !fonts.active
        }
        Loader {
            id: fonts
            active: false
            y: bar.upwards ? -height - 10 : parent.height + 10
            sourceComponent: FontList {
                current: bar.family
                onPicked: family => {
                    bar.familyPicked(family);
                    bar.closeList();
                    bar.done();
                }
                onClosed: {
                    bar.closeList();
                    bar.done();
                }
            }
        }
    }
    Item {
        width: 4
        height: 1
    }
    NumberStepper {
        anchors.verticalCenter: parent.verticalCenter
        value: bar.size
        least: 8
        most: 200
        unit: "px"
        onPicked: value => bar.sizePicked(value)
    }
    ToolButton {
        icon: "palette"
        mark: bar.colour
        label: Language.tr("Color", "Colour")
        onClicked: bar.coloursRequested()
    }
}
