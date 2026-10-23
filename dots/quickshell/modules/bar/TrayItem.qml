pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

Item {
    id: tile
    required property var item
    required property var barWindow
    signal menuRequested(var item, real positionX)
    implicitHeight: Appearance.barControlHeight
    implicitWidth: 14

    Image {
        anchors.centerIn: parent
        height: 14
        width: 14
        source: tile.item.icon
    }
    BarTooltip {
        target: tile
        text: tile.item.tooltipTitle || tile.item.title || tile.item.id || Language.t("Aplicación de la bandeja")
        hovered: mouse.containsMouse && !mouse.pressed
    }
    MouseArea {
        id: mouse
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onClicked: event => {
            const item = tile.item;
            if (event.button === Qt.RightButton || (event.button === Qt.LeftButton && item.onlyMenu)) {
                if (item.hasMenu) {
                    const point = mapToItem(tile.barWindow.contentItem, event.x, height);
                    tile.menuRequested(item, Math.round(point.x));
                }
            } else if (event.button === Qt.MiddleButton) {
                item.secondaryActivate();
            } else {
                item.activate();
            }
        }
    }
}
