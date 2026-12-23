pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

// One native popup owns both columns; entering a submenu never needs a new
// input serial. Close before resizing/reanchoring the dock on a setting change.
PopupWindow {
    id: menu

    readonly property real childWidth: 132
    required property var dockWindow
    readonly property real extraWidth: positionOpen ? childWidth + 3 : 0
    readonly property bool growLeft: dockWindow.horizontal ? rootX > (dockWindow.width - mainWidth) / 2 : DockConfig.position === "right"
    readonly property int mainHeight: 138 + (DockConfig.error ? 42 : 0)
    readonly property real mainWidth: 252
    property bool positionOpen: false
    readonly property real rootX: Math.max(8, Math.min(sourcePoint.x - mainWidth / 2, dockWindow.width - mainWidth - 8))
    property point sourcePoint: Qt.point(0, 0)
    signal settingsRequested

    function commit(action) {
        visible = false;
        Qt.callLater(action);
    }
    function open(source, x, y) {
        sourcePoint = source.mapToItem(dockWindow.contentItem, x, y);
        positionOpen = false;
        visible = true;
    }

    anchor.rect.x: dockWindow.horizontal ? rootX - (growLeft ? extraWidth : 0) : DockConfig.position === "left" ? dockWindow.bodyX + dockWindow.bodyWidth + 8 : dockWindow.bodyX - implicitWidth - 8
    anchor.rect.y: dockWindow.horizontal ? dockWindow.bodyY - implicitHeight - 8 : Math.max(8, Math.min(sourcePoint.y - implicitHeight / 2, dockWindow.height - implicitHeight - 8))
    anchor.window: dockWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: mainHeight
    implicitWidth: mainWidth + extraWidth
    objectName: "dock-settings-menu"
    visible: false

    onVisibleChanged: if (!visible)
        positionOpen = false

    MenuSurface {
        height: menu.mainHeight
        legacyRadius: 12
        width: menu.mainWidth
        x: menu.growLeft ? menu.extraWidth : 0

        Column {
            spacing: 2
            width: parent.width - 12
            x: 6
            y: 6

            Text {
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                height: 24
                leftPadding: 8
                text: "Dock"
                verticalAlignment: Text.AlignVCenter
                width: parent.width
            }
            Repeater {
                model: [
                    {
                        id: "hide",
                        title: Language.t("Ocultar automáticamente"),
                        checked: DockConfig.autoHide
                    },
                    {
                        id: "zoom",
                        title: Language.t("Ampliar iconos al pasar el cursor"),
                        checked: DockConfig.magnificationEnabled
                    },
                    {
                        id: "position",
                        title: Language.t("Posición en la pantalla"),
                        checked: false
                    },
                    {
                        id: "more",
                        title: Language.tr("Más opciones del Dock…", "More Dock options…"),
                        checked: false
                    }
                ]

                Rectangle {
                    id: row

                    required property var modelData

                    objectName: "dock-setting-" + modelData.id
                    color: mouse.containsMouse || modelData.id === "position" && menu.positionOpen ? Theme.accent : "transparent"
                    height: 24
                    radius: DesktopStyle.i3 ? 0 : 4
                    width: parent.width

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(mouse.containsMouse || row.modelData.id === "position" && menu.positionOpen, mouse.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: row.modelData.id === "more" ? "tune" : "check"
                        visible: row.modelData.checked || row.modelData.id === "more"
                        x: 5
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(mouse.containsMouse || row.modelData.id === "position" && menu.positionOpen, mouse.containsMouse || row.modelData.id === "position" && menu.positionOpen ? Theme.onAccent : Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: row.modelData.title
                        x: 27
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(mouse.containsMouse || menu.positionOpen, mouse.containsMouse || menu.positionOpen ? Theme.onAccent : Theme.muted)
                        font.family: Appearance.uiFont
                        font.pixelSize: 16
                        text: menu.growLeft ? "‹" : "›"
                        visible: row.modelData.id === "position"
                    }
                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        enabled: DockConfig.ready
                        hoverEnabled: true

                        onClicked: {
                            if (row.modelData.id === "position")
                                menu.positionOpen = true;
                            else if (row.modelData.id === "hide")
                                menu.commit(() => DockConfig.setAutoHide(!DockConfig.autoHide));
                            else if (row.modelData.id === "more")
                                menu.commit(() => menu.settingsRequested());
                            else
                                menu.commit(() => DockConfig.setMagnificationEnabled(!DockConfig.magnificationEnabled));
                        }
                        onEntered: {
                            if (row.modelData.id === "position")
                                branchDelay.restart();
                            else
                                menu.positionOpen = false;
                        }
                        onExited: branchDelay.stop()

                        Timer {
                            id: branchDelay

                            interval: 160

                            onTriggered: if (mouse.containsMouse)
                                menu.positionOpen = true
                        }
                    }
                }
            }
            Text {
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                leftPadding: 6
                text: DockConfig.error
                visible: text.length > 0
                width: parent.width - 12
                wrapMode: Text.Wrap
            }
        }
    }
    MenuSurface {
        height: 84
        legacyRadius: 12
        visible: menu.positionOpen
        width: menu.childWidth
        x: menu.growLeft ? 0 : menu.mainWidth + 3
        y: Math.max(0, menu.mainHeight - height)

        Column {
            width: parent.width - 12
            x: 6
            y: 6

            Repeater {
                model: [
                    {
                        id: "left",
                        title: Language.t("Izquierda")
                    },
                    {
                        id: "bottom",
                        title: Language.t("Abajo")
                    },
                    {
                        id: "right",
                        title: Language.t("Derecha")
                    }
                ]

                Rectangle {
                    id: placement

                    required property var modelData

                    color: hover.containsMouse ? Theme.accent : "transparent"
                    height: 24
                    radius: DesktopStyle.i3 ? 0 : 4
                    width: parent.width

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(hover.containsMouse, hover.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                        text: "check"
                        visible: DockConfig.position === placement.modelData.id
                        x: 4
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        color: Appearance.menuInk(hover.containsMouse, hover.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: placement.modelData.title
                        x: 26
                    }
                    MouseArea {
                        id: hover

                        anchors.fill: parent
                        enabled: DockConfig.ready
                        hoverEnabled: true

                        onClicked: menu.commit(() => DockConfig.setPosition(placement.modelData.id))
                    }
                }
            }
        }
    }
}
