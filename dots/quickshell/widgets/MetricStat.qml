pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// One labelled reading of a metric popup, with an optional usage bar.
Rectangle {
    id: stat
    property string label: ""
    property string value: "—"
    property string detail: ""
    property real progress: -1
    height: column.implicitHeight + 20
    radius: DesktopStyle.i3 ? 0 : 10
    color: Appearance.control
    Column {
        id: column
        x: 12; y: 10; width: parent.width - 24; spacing: 5
        Text {
            width: parent.width
            text: stat.label
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
        }
        Text {
            width: parent.width
            text: stat.value
            textFormat: Text.PlainText; elide: Text.ElideRight
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 13
        }
        Text {
            width: parent.width
            visible: stat.detail !== ""
            text: stat.detail
            textFormat: Text.PlainText; elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 10
        }
        UsageBar {
            width: parent.width
            visible: stat.progress >= 0
            progress: stat.progress
        }
    }
}
