pragma ComponentBehavior: Bound
import Quickshell.Services.SystemTray
import QtQuick
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../widgets"

Rectangle {
    id: tray

    required property var barWindow

    signal menuRequested(var item, real positionX)

    color: "transparent"
    height: Appearance.barControlHeight
    radius: DesktopStyle.i3 ? 0 : 4
    visible: trayRow.width > 0
    width: trayRow.width + 8

    Row {
        id: trayRow

        anchors.centerIn: parent
        spacing: 6

        Repeater {
            model: SystemTray.items

            Item {
                id: trayItem
                required property var modelData

                height: Appearance.barControlHeight
                visible: !Defaults.trayHidden(modelData)
                width: 14

                Image {
                    anchors.centerIn: parent
                    height: 14
                    source: parent.modelData.icon
                    smooth: true
                    mipmap: true
                    width: 14
                }
                BarTooltip {
                    target: trayItem
                    text: trayItem.modelData.tooltipTitle || trayItem.modelData.title || trayItem.modelData.id || Language.t("Aplicación de la bandeja")
                    hovered: trayMouse.containsMouse && !trayMouse.pressed
                }
                MouseArea {
                    id: trayMouse
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

                    onClicked: event => {
                        const item = parent.modelData;
                        if (event.button === Qt.RightButton || (event.button === Qt.LeftButton && item.onlyMenu)) {
                            if (item.hasMenu) {
                                // Place tray menus below the top bar.
                                const point = mapToItem(tray.barWindow.contentItem, event.x, height);
                                tray.menuRequested(item, Math.round(point.x));
                            }
                        } else if (event.button === Qt.MiddleButton) {
                            item.secondaryActivate();
                        } else {
                            item.activate();
                        }
                    }
                }
            }
        }
    }
}
