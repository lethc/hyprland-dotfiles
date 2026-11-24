pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// A card that opens a subpage: icon, title, one-line summary, chevron.
AbstractButton {
    id: link
    property string symbol: ""
    property string title: ""
    property string detail: ""
    property string value: ""
    width: parent ? parent.width : 0
    height: 58
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: title
    Keys.onReturnPressed: clicked()
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : 10
        color: link.down ? Appearance.pressed : link.hovered ? Appearance.hover : Theme.alpha(Theme.surface, Appearance.light ? .9 : .7)
        border.width: link.visualFocus ? 1 : 0
        border.color: Theme.accent
    }
    contentItem: Item {
        Text {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: link.symbol
            font.family: "Material Symbols Rounded"
            font.pixelSize: 24
            color: Theme.accent
        }
        Column {
            x: 52
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - valueText.implicitWidth - 52
            spacing: 3
            Text {
                width: parent.width
                text: link.title
                elide: Text.ElideRight
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 13
            }
            Text {
                visible: link.detail !== ""
                width: parent.width
                text: link.detail
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
        }
        Text {
            id: valueText
            anchors.right: chevron.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: link.value
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
        Text {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "chevron_right"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 20
            color: Theme.muted
        }
    }
}
