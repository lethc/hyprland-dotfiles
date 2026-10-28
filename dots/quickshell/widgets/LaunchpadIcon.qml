pragma ComponentBehavior: Bound
import QtQuick
import "../core"

Rectangle {
    id: icon
    radius: width * .25
    color: Appearance.selection
    Grid {
        anchors.centerIn: parent
        columns: 3
        spacing: icon.width * .055
        Repeater {
            model: 9
            Rectangle {
                required property int index
                width: icon.width * .16; height: width
                radius: width * .3
                color: index % 2 ? Theme.text : Theme.accent
                opacity: index % 2 ? .85 : 1
            }
        }
    }
}
