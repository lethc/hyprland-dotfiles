pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The answer a metric popup opens with: a gauge, one large figure and its context.
Item {
    id: headline
    property real percentage: -1
    property string symbol: ""
    property string value: "—"
    property string caption: ""
    property string detail: ""
    implicitHeight: 84
    MetricGauge {
        id: gauge
        x: 0; anchors.verticalCenter: parent.verticalCenter
        width: 76; height: 76
        percentage: headline.percentage
        labelVisible: false
        Text {
            anchors.centerIn: parent
            text: headline.symbol
            color: gauge.available ? Theme.text : Theme.muted
            font.family: "Material Symbols Rounded"; font.pixelSize: 26
        }
    }
    Column {
        x: gauge.width + 16; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x; spacing: 3
        Text {
            width: parent.width
            text: headline.value
            elide: Text.ElideRight
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 24; font.bold: true
        }
        Text {
            width: parent.width
            text: headline.caption
            visible: text !== ""
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 12
        }
        Text {
            width: parent.width
            text: headline.detail
            visible: text !== ""
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
        }
    }
}
