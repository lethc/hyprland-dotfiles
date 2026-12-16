pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// One tray icon of the i3 bar: a bare 14 px icon with no hover background, as in
// i3bar. I3Bar puts it in a BarReorderItem, so it moves like the other bars' controls.
Item {
    id: icon

    required property var item
    required property var barWindow

    signal menuRequested(var item, real positionX)

    implicitHeight: Appearance.barControlHeight
    implicitWidth: 14

    Image {
        anchors.centerIn: parent
        height: 14
        source: icon.item.icon
        smooth: true
        mipmap: true
        width: 14
    }
    BarTooltip {
        target: icon
        text: icon.item.tooltipTitle || icon.item.title || icon.item.id || Language.t("Aplicación de la bandeja")
        hovered: mouse.containsMouse && !mouse.pressed
    }
    MouseArea {
        id: mouse
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true

        onClicked: event => {
            const item = icon.item;
            if (event.button === Qt.RightButton || (event.button === Qt.LeftButton && item.onlyMenu)) {
                if (item.hasMenu) {
                    const point = mapToItem(icon.barWindow.contentItem, event.x, height);
                    icon.menuRequested(item, Math.round(point.x));
                }
            } else if (event.button === Qt.MiddleButton) {
                item.secondaryActivate();
            } else {
                item.activate();
            }
        }
    }
}
