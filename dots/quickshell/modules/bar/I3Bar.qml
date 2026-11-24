pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../services"
import "../../core/NetworkRate.js" as Rate
import "I3Logic.js" as I3

// i3bar look: workspace buttons on the left, an i3status line and the tray
// on the right, in i3wm's stock colours and a small monospace font.
Rectangle {
    id: root

    required property var barWindow
    // Shared DesktopState: the same audio status and commands as other styles.
    property var desktop: null
    readonly property var colors: DesktopStyle.i3Colors
    readonly property string output: barWindow.screen?.name ?? ""
    readonly property bool monitorFocused: barWindow.isFocused

    signal workspaceRequested(string name)
    signal statusRequested(string module, var item)
    signal trayMenuRequested(var item, real positionX)

    color: colors.background

    function blockColor(kind) {
        return kind === "good" ? colors.good : kind === "degraded" ? colors.degraded : kind === "bad" ? colors.bad : colors.statusline;
    }

    Row {
        id: buttons
        objectName: "i3-workspaces"
        x: 2
        height: parent.height
        spacing: 2

        Repeater {
            model: I3.workspaces(Hyprland.workspaces.values, root.output)

            Rectangle {
                id: button
                required property var modelData
                readonly property var palette: root.colors[I3.colorClass(modelData, root.monitorFocused)]
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - 4
                width: Math.max(height, name.implicitWidth + 10)
                color: palette.background
                border.width: 1
                border.color: palette.border

                Text {
                    id: name
                    anchors.centerIn: parent
                    text: I3.label(button.modelData.name)
                    color: button.palette.text
                    font.family: DesktopStyle.monoFont
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.workspaceRequested(button.modelData.name)
                }
            }
        }
    }

    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 4
        height: parent.height
        layoutDirection: Qt.RightToLeft
        spacing: 8

        TrayCapsule {
            anchors.verticalCenter: parent.verticalCenter
            barWindow: root.barWindow
            onMenuRequested: (item, positionX) => root.trayMenuRequested(item, positionX)
        }

        Row {
            objectName: "i3-status"
            height: parent.height
            layoutDirection: Qt.LeftToRight

            Repeater {
                model: I3StatusState.blocks

                Item {
                    id: block
                    required property var modelData
                    required property int index
                    // Which system-details page a click opens.
                    readonly property string metricKey: ({memory: "ram", disk: "disk", network_speed: "network-speed"})[modelData.name] || "cpu"
                    // Volume is filled from the live audio state, not the script.
                    readonly property bool isVolume: modelData.name === "volume"
                    readonly property var audio: root.desktop?.audioStatus ?? null
                    readonly property bool muted: isVolume && audio?.alt === "mute"
                    readonly property string shownText: !isVolume ? modelData.text
                        : (muted ? modelData.muted || modelData.text : modelData.text).replace(/%volume/g, audio ? audio.percentage + "%" : "—")
                    // Network speed: the bar fills in the shared readings.
                    readonly property bool isSpeed: modelData.name === "network_speed"
                    readonly property var speed: modelData.speed ?? {}
                    readonly property string downText: (speed.down ?? "↓ %down").replace(/%down/g, Rate.format(root.desktop?.networkTraffic?.download))
                    readonly property string upText: (speed.up ?? "↑ %up").replace(/%up/g, Rate.format(root.desktop?.networkTraffic?.upload))
                    // The arrows in i3's blue, the value in the status line colour.
                    function styled(text) {
                        const safe = text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
                        return safe.replace(/([↓↑])/g, '<font color="' + root.colors.arrow + '">$1</font>');
                    }
                    // Two lines when they fit in the bar's height, else side by side.
                    readonly property bool stacked: speed.layout === "stacked" || (speed.layout !== "inline" && root.height >= 2 * speedMetrics.height + 2)
                    height: parent.height
                    width: (isSpeed ? speedBox.width : text.implicitWidth) + (index > 0 ? 13 : 4)

                    // i3bar draws a thin separator between status blocks.
                    Rectangle {
                        visible: block.index > 0
                        x: 4
                        width: 1
                        height: parent.height - 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.colors.separator
                    }
                    Text {
                        id: text
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !block.isSpeed
                        text: block.shownText
                        color: root.blockColor(block.muted ? "degraded" : block.modelData.color)
                        font.family: DesktopStyle.monoFont
                        font.pixelSize: 11
                    }
                    TextMetrics {
                        id: speedMetrics
                        font.family: DesktopStyle.monoFont
                        font.pixelSize: 9
                        font.bold: true
                        text: "↓ 1000 Mbps"
                    }
                    Item {
                        id: speedBox
                        visible: block.isSpeed
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: block.stacked ? Math.ceil(speedMetrics.advanceWidth) : inlineRow.width
                        height: block.stacked ? 2 * speedMetrics.height : speedMetrics.height
                        Column {
                            visible: block.stacked
                            anchors.fill: parent
                            Text {
                                width: parent.width
                                height: speedMetrics.height
                                text: block.styled(block.downText)
                                textFormat: Text.StyledText
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                                color: root.colors.statusline
                                font: speedMetrics.font
                            }
                            Text {
                                width: parent.width
                                height: speedMetrics.height
                                text: block.styled(block.upText)
                                textFormat: Text.StyledText
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                                color: root.colors.statusline
                                font: speedMetrics.font
                            }
                        }
                        Row {
                            id: inlineRow
                            visible: !block.stacked
                            spacing: 8
                            Text {
                                text: block.styled(block.downText)
                                textFormat: Text.StyledText
                                color: root.colors.statusline
                                font.family: DesktopStyle.monoFont
                                font.pixelSize: 11
                            }
                            Text {
                                text: block.styled(block.upText)
                                textFormat: Text.StyledText
                                color: root.colors.statusline
                                font.family: DesktopStyle.monoFont
                                font.pixelSize: 11
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // Volume: click opens audio settings, right click mutes,
                        // the wheel steps 5 %, as on the other bars.
                        onClicked: event => {
                            if (block.isVolume && event.button === Qt.RightButton)
                                root.desktop?.audioCommand(["mute", "toggle"]);
                            else if (event.button === Qt.LeftButton)
                                root.statusRequested(block.modelData.name, block);
                        }
                        onWheel: event => {
                            if (!block.isVolume || !event.angleDelta.y)
                                return;
                            root.desktop?.audioCommand(["change", event.angleDelta.y > 0 ? "+5%" : "-5%"]);
                        }
                    }
                }
            }
        }
    }
}
