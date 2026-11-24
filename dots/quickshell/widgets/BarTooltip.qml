pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"

// A separate, non-grabbing surface keeps hints outside the 24 px bar.
PopupWindow {
    id: tooltip

    required property Item target
    property bool hovered: false
    property string text: ""
    property bool armed: false
    readonly property var barWindow: target ? target.QsWindow.window : null
    property point targetPoint: Qt.point(0, 0)

    anchor.window: barWindow
    anchor.rect.x: barWindow ? Math.max(8, Math.min(targetPoint.x - implicitWidth / 2, barWindow.width - implicitWidth - 8)) : 0
    anchor.rect.y: barWindow ? (DesktopStyle.deepin ? DesktopStyle.popupY(barWindow.height, implicitHeight, 6) : barWindow.height + 6) : 0
    color: "transparent"
    grabFocus: false
    implicitWidth: Math.min(Math.ceil(metrics.advanceWidth) + 20, 420, barWindow ? barWindow.width - 16 : 420)
    implicitHeight: label.implicitHeight + 12
    visible: hovered && armed && text.length > 0 && barWindow !== null

    onHoveredChanged: {
        armed = false;
        if (hovered)
            delay.restart();
        else
            delay.stop();
    }

    Timer {
        id: delay
        interval: 450
        onTriggered: {
            if (tooltip.barWindow) {
                // Resolve after layout: mapToItem does not track ancestor moves.
                tooltip.targetPoint = tooltip.target.mapToItem(tooltip.barWindow.contentItem, tooltip.target.width / 2, 0);
                tooltip.armed = true;
            }
        }
    }
    TextMetrics {
        id: metrics
        font: label.font
        text: tooltip.text
    }
    MenuSurface {
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : DesktopStyle.deepin ? 6 : 12)
        Text {
            id: label
            x: 10
            y: 6
            width: tooltip.implicitWidth - 20
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: tooltip.text
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }
    }
}
