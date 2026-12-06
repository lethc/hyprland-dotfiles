pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A process and its share of a resource: name, figure and a relative bar.
Item {
    id: row
    property string name: ""
    property string value: ""
    property real progress: -1
    height: 30
    Text {
        x: 2; y: 0; width: parent.width - valueText.width - 14
        text: row.name
        textFormat: Text.PlainText; elide: Text.ElideRight
        color: Theme.text
        font.family: Appearance.uiFont; font.pixelSize: 12
    }
    Text {
        id: valueText
        anchors.right: parent.right; anchors.rightMargin: 2; y: 0
        text: row.value
        color: Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 12
    }
    UsageBar {
        y: 22; width: parent.width
        thickness: 2
        visible: row.progress >= 0
        progress: row.progress
    }
}
