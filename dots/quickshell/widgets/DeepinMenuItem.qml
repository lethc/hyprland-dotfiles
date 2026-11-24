pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

MenuItem {
    id: item
    implicitHeight: DesktopStyle.deepin ? 26 : 30
    opacity: enabled ? 1 : .45
    background: Rectangle {
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : DesktopStyle.deepin ? 5 : 6)
        color: item.highlighted ? Theme.accent : "transparent"
    }
    contentItem: Text {
        text: item.text
        color: Appearance.menuInk(item.highlighted, item.highlighted ? Theme.onAccent : Theme.text)
        font.family: Appearance.uiFont
        font.pixelSize: 12
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
