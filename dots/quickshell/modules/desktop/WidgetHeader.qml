import QtQuick
import "../../core"
import "countdowns"

// The top line of a list widget: its name, the count and what does not fit.
Item {
    id: header
    property string title: ""
    property string count: ""
    property bool complete: false
    property int hiddenRows: 0
    property real unit: 1
    height: 38 * unit

    CountdownLabel {
        x: 16 * header.unit
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2 * header.unit
        text: header.title
        font.pixelSize: 15 * header.unit
        font.weight: Font.DemiBold
    }
    CountdownLabel {
        objectName: "widget-count"
        anchors.right: parent.right
        anchors.rightMargin: 16 * header.unit
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2 * header.unit
        text: header.count + (header.hiddenRows ? " · " + Language.tr(header.hiddenRows + " más", header.hiddenRows + " more") : "")
        color: header.complete ? Theme.accent : Theme.muted
        font.pixelSize: 12 * header.unit
    }
}
