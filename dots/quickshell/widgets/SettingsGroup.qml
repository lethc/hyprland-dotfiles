pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A titled card of SettingsRow items, separated by hairlines.
Column {
    id: group
    property string title: ""
    property string detail: ""
    default property alias content: list.data
    width: parent ? parent.width : 0
    spacing: 8
    Text {
        visible: group.title !== ""
        width: parent.width
        leftPadding: 2
        text: group.title
        elide: Text.ElideRight
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 14
        font.bold: true
    }
    Text {
        visible: group.detail !== ""
        width: parent.width
        leftPadding: 2
        topPadding: -4
        text: group.detail
        wrapMode: Text.WordWrap
        color: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    Rectangle {
        width: parent.width
        height: list.implicitHeight
        visible: list.implicitHeight > 0
        radius: DesktopStyle.i3 ? 0 : 10
        color: Theme.alpha(Theme.surface, Appearance.light ? .9 : .7)
        Column {
            id: list
            width: parent.width
        }
    }
}
