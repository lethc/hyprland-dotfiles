pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import Qt5Compat.GraphicalEffects
import "../../core"
import "../../widgets"

Item {
    id: tile
    required property var item
    required property var barWindow
    readonly property string trayId: String(item.id).toLowerCase()
    readonly property bool telegram: trayId === "telegramdesktop"
    readonly property bool blueberry: trayId === "blueberry"
    // Electron shares the generic tray ID across apps. Match ChatGPT's label too.
    readonly property bool chatgpt: (trayId === "chrome_status_icon_1"
        && [item.tooltipTitle, item.title].some(label => /^(chatgpt|codex)$/i.test(String(label).trim())))
        || trayId === "codex-desktop"
    readonly property bool customGlyph: blueberry || chatgpt
    readonly property real iconInk: Appearance.light ? 0 : 1
    readonly property string iconSource: {
        if (blueberry)
            return Paths.trayBluetooth;
        if (chatgpt)
            return Paths.trayChatGPT;
        if (!telegram)
            return item.icon;
        // The desktop app icon can win lookup for Telegram's status name.
        const name = item.status === Status.NeedsAttention ? "telegram-attention-panel" : "telegram-panel";
        const themed = Theme.themedIcon(name);
        return themed !== name ? themed : Quickshell.iconPath(name, "telegram-panel");
    }
    signal menuRequested(var item, real positionX)
    implicitHeight: Appearance.barControlHeight
    implicitWidth: DesktopStyle.deepin ? 22 : (telegram || customGlyph) ? 18 : 14

    Rectangle {
        anchors.centerIn: parent
        width: DesktopStyle.deepin?tile.width:tile.height
        height: DesktopStyle.deepin?28:tile.height
        radius: DesktopStyle.deepin?4:height/2
        color: mouse.pressed ? Appearance.pressed : mouse.containsMouse ? Appearance.hover : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: 140
            }
        }
        SurfaceEdge {
            anchors.fill: parent
            radius: parent.radius
            strength: .5
            visible: !DesktopStyle.deepin && mouse.containsMouse
        }
    }
    Image {
        id: trayImage
        anchors.centerIn: parent
        height: tile.telegram ? 20 : tile.customGlyph ? 18 : 14
        width: height
        source: tile.iconSource
        smooth: true
        mipmap: true
        visible: false
    }
    ColorOverlay {
        anchors.fill: trayImage
        source: trayImage
        color: Qt.rgba(tile.iconInk, tile.iconInk, tile.iconInk, 1)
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
