pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// One line of a SettingsGroup: a label (and optional detail) on the left and
// whatever controls are placed inside it on the right.
Item {
    id: row
    property string title: ""
    property string detail: ""
    property bool divider: !Positioner.isFirstItem
    default property alias trailing: slot.data
    width: parent ? parent.width : 0
    height: Math.max(46, labels.implicitHeight + 22)

    Rectangle {
        visible: row.divider
        x: 14
        width: parent.width - 28
        height: 1
        color: Appearance.divider
    }
    Column {
        id: labels
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(80, parent.width - x - slot.width - 34)
        spacing: 2
        Text {
            width: parent.width
            text: row.title
            elide: Text.ElideRight
            color: Theme.text
            font.family: "Google Sans Flex"
            font.pixelSize: 13
        }
        Text {
            visible: row.detail !== ""
            width: parent.width
            text: row.detail
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 11
        }
    }
    Row {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
