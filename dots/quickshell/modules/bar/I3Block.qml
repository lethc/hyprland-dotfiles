pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../core/NetworkRate.js" as Rate

// One i3status block of the i3 bar: its text in i3's colours, the thin separator
// before it when another block comes first, and the click actions of its module.
// I3Bar puts it in a BarReorderItem, so it moves like the controls of the other bars.
Item {
    id: block

    required property var colors
    // Shared DesktopState: live audio and network readings.
    property var desktop: null
    // The block as the poller reports it: {name, text, color, speed, muted}.
    property var info: null
    // Another block sits right before this one: i3bar draws a line between them.
    property bool separated: false

    signal statusRequested(string module, var item)

    readonly property string name: info?.name ?? ""
    // Which system-details page a click opens.
    readonly property string metricKey: ({memory: "ram", disk: "disk", network_speed: "network-speed"})[name] || "cpu"
    // Volume is filled from the live audio state, not the script.
    readonly property bool isVolume: name === "volume"
    readonly property var audio: desktop?.audioStatus ?? null
    readonly property bool muted: isVolume && audio?.alt === "mute"
    readonly property string shownText: !isVolume ? (info?.text ?? "")
        : (muted ? info?.muted || info?.text : info?.text ?? "").replace(/%volume/g, audio ? audio.percentage + "%" : "—")
    // Network speed: the bar fills in the shared readings.
    readonly property bool isSpeed: name === "network_speed"
    readonly property var speed: info?.speed ?? {}
    readonly property string downText: (speed.down ?? "↓ %down").replace(/%down/g, Rate.format(desktop?.networkTraffic?.download))
    readonly property string upText: (speed.up ?? "↑ %up").replace(/%up/g, Rate.format(desktop?.networkTraffic?.upload))
    // Two lines when they fit in the bar's height, else side by side.
    readonly property bool stacked: speed.layout === "stacked" || (speed.layout !== "inline" && Appearance.barHeight >= 2 * speedMetrics.height + 2)

    // The arrows in i3's blue, the value in the status line colour.
    function styled(text) {
        const safe = text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        return safe.replace(/([↓↑])/g, '<font color="' + colors.arrow + '">$1</font>');
    }
    function blockColor(kind) {
        return kind === "good" ? colors.good : kind === "degraded" ? colors.degraded : kind === "bad" ? colors.bad : colors.statusline;
    }

    implicitHeight: Appearance.barControlHeight
    implicitWidth: isSpeed ? speedBox.width : text.implicitWidth

    // i3bar draws a thin separator between status blocks: 9 px before this one, in the middle
    // of the 13 px gap, and hidden while editing so it does not wiggle with the block.
    Rectangle {
        visible: block.separated && !BarLayout.unlocked
        x: -9
        width: 1
        height: Appearance.barHeight - 8
        anchors.verticalCenter: parent.verticalCenter
        color: block.colors.separator
    }
    Text {
        id: text
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !block.isSpeed
        text: block.shownText
        color: block.blockColor(block.muted ? "degraded" : block.info?.color)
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
                color: block.colors.statusline
                font: speedMetrics.font
            }
            Text {
                width: parent.width
                height: speedMetrics.height
                text: block.styled(block.upText)
                textFormat: Text.StyledText
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
                color: block.colors.statusline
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
                color: block.colors.statusline
                font.family: DesktopStyle.monoFont
                font.pixelSize: 11
            }
            Text {
                text: block.styled(block.upText)
                textFormat: Text.StyledText
                color: block.colors.statusline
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
                block.desktop?.audioCommand(["mute", "toggle"]);
            else if (event.button === Qt.LeftButton)
                block.statusRequested(block.name, block);
        }
        onWheel: event => {
            if (!block.isVolume || !event.angleDelta.y)
                return;
            block.desktop?.audioCommand(["change", event.angleDelta.y > 0 ? "+5%" : "-5%"]);
        }
    }
}
