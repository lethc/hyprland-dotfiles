pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

MenuItem {
    id:item
    implicitHeight:30
    opacity:enabled?1:.45
    background:Rectangle{radius:6;color:item.highlighted?Theme.accent:"transparent"}
    contentItem:Text{text:item.text;color:item.highlighted?Theme.onAccent:Theme.text;font.family:"Google Sans Flex";font.pixelSize:12;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
}
