pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/ControlLayout.js" as Layout

Item {
    id: tile
    required property string controlId
    property var info: ({})
    property string shape: "circle"
    property bool editing: false
    property bool previewOnly: false
    property bool ghost: false
    property string dragSource: "panel"
    signal triggered
    signal detailsRequested
    signal menuRequested
    signal valueCommitted(real value)
    signal mediaCommand(string command)
    signal resizeRequested(string shape)
    signal removed
    signal dragBegin(var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragEnd(var item, real x, real y)
    readonly property bool circle: shape === "circle"
    readonly property bool appSquare: shape === "square" && info.kind === "app"
    opacity: !ghost && ControlCenter.drag?.id === controlId ? .3 : 1
    Accessible.name: info.name || controlId
    Accessible.role: Accessible.Button
    Rectangle {
        anchors.fill: parent
        radius: tile.circle ? width / 2 : tile.shape === "square" ? 20 : Math.min(32, height / 2)
        // Always keep the neutral glass beneath the tint, so active controls
        // remain readable over bright wallpapers as well as dark ones.
        color: Appearance.panel
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Appearance.selection
            visible: !!tile.info.active
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Appearance.hover
            opacity: hover.hovered && !tile.editing ? .5 : 0
        }
    }
    HoverHandler {
        id: hover
    }
    ToolTip.visible: hover.hovered && !tile.editing
    ToolTip.text: (info.name || controlId) + (info.subtitle ? "\n" + info.subtitle : "")
    ToolTip.delay: 650
    MouseArea {
        anchors.fill: parent
        enabled: !tile.editing && !tile.previewOnly
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                tile.menuRequested();
            else
                tile.triggered();
        }
    }
    Image {
        id: appIcon
        width: tile.appSquare ? 56 : tile.circle ? 36 : 26
        height: width
        x: tile.circle || tile.appSquare ? (parent.width - width) / 2 : 12
        y: tile.circle ? (parent.height - height) / 2 : tile.appSquare ? 24 : 12
        source: tile.info.iconSource || ""
        fillMode: Image.PreserveAspectFit
        visible: source.toString().length > 0 && status === Image.Ready
    }
    Text {
        x: tile.circle ? (parent.width - width) / 2 : 12
        y: tile.circle ? (parent.height - height) / 2 : 12
        visible: !appIcon.visible
        text: tile.info.icon || "widgets"
        color: tile.info.active ? Theme.accent : Theme.text
        font.family: "Material Symbols Rounded"
        font.pixelSize: tile.circle ? 28 : 24
    }
    Text {
        x: tile.appSquare ? 8 : 44
        y: tile.appSquare ? 94 : 11
        width: parent.width - x - (tile.info.details && !tile.appSquare ? 26 : 10)
        visible: !tile.circle
        text: tile.info.name || tile.controlId
        textFormat: Text.PlainText
        elide: Text.ElideRight
        horizontalAlignment: tile.appSquare ? Text.AlignHCenter : Text.AlignLeft
        color: Theme.text
        font.family: "Google Sans Flex"
        font.pixelSize: 12
        font.bold: true
    }
    Text {
        x: tile.shape === "square" ? (cover.visible ? 72 : 14) : 44
        y: tile.shape === "square" ? 53 : 30
        width: parent.width - x - 12
        height: tile.shape === "square" ? 48 : 18
        visible: !tile.circle && !tile.appSquare && !tile.info.slider
        text: tile.info.subtitle || ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        wrapMode: tile.shape === "square" ? Text.Wrap : Text.NoWrap
        maximumLineCount: 2
        color: Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
    Image {
        id: cover
        x: 14
        y: 48
        width: 48
        height: 48
        visible: tile.shape === "square" && !!tile.info.media && source.toString().length > 0 && status === Image.Ready
        source: tile.info.artwork || ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Text {
        anchors.centerIn: parent
        visible: tile.shape === "square" && !!tile.info.slider
        text: Math.round(level.pressed ? level.value : tile.info.value || 0) + "%"
        color: Theme.text
        font.family: "Google Sans Flex"
        font.pixelSize: 26
        font.bold: true
    }
    Slider {
        id: level
        x: 12
        y: parent.height - 31
        width: parent.width - 24
        height: 24
        visible: !tile.circle && !!tile.info.slider
        enabled: !tile.editing && !tile.previewOnly && tile.info.enabled !== false
        from: tile.info.minimum || 0
        to: 100
        stepSize: 1
        Binding {
            target: level
            property: "value"
            value: tile.info.value || 0
            when: !level.pressed
        }
        onMoved: if (!pressed)
            tile.valueCommitted(value)
        onPressedChanged: if (!pressed)
            tile.valueCommitted(value)
        background: Rectangle {
            x: level.leftPadding
            y: (level.height - height) / 2
            width: level.availableWidth
            height: 6
            radius: 3
            color: Appearance.hover
            Rectangle {
                width: parent.width * level.visualPosition
                height: parent.height
                radius: 3
                color: Theme.accent
            }
        }
        handle: Rectangle {
            x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
            y: (level.height - height) / 2
            width: 14
            height: 14
            radius: 7
            color: Theme.text
        }
    }
    Row {
        visible: tile.shape === "square" && !!tile.info.media
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 42
        spacing: 6
        Repeater {
            model: ["previous", tile.info.playing ? "pause" : "play", "next"]
            ChoiceChip {
                required property string modelData
                width: 34
                height: 28
                enabled: !tile.editing && !tile.previewOnly && tile.info.enabled !== false && (modelData === "previous" ? tile.info.canPrevious !== false : modelData === "next" ? tile.info.canNext !== false : tile.info.canToggle !== false)
                contentItem: Text {
                    text: modelData === "previous" ? "skip_previous" : modelData === "next" ? "skip_next" : modelData === "pause" ? "pause" : "play_arrow"
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 21
                    color: Theme.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                onClicked: tile.mediaCommand(modelData)
            }
        }
    }
    ChoiceChip {
        x: parent.width - 28
        y: 6
        width: 22
        height: 24
        text: "›"
        visible: !tile.circle && !!tile.info.details && !tile.editing && !tile.previewOnly
        onClicked: tile.detailsRequested()
    }
    MouseArea {
        id: editor
        preventStealing: true
        anchors.fill: parent
        visible: tile.editing || tile.previewOnly
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point start
        property bool moving: false
        onPressed: event => {
            start = Qt.point(event.x, event.y);
            moving = false;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            if (!moving && Math.hypot(event.x - start.x, event.y - start.y) > 8) {
                moving = true;
                tile.dragBegin(tile, event.x, event.y);
            }
            if (moving)
                tile.dragMove(tile, event.x, event.y);
        }
        onReleased: event => {
            if (moving)
                tile.dragEnd(tile, event.x, event.y);
        }
        onClicked: if (!moving)
            tile.menuRequested()
        onCanceled: {
            moving = false;
            ControlCenter.cancelDrag();
        }
    }
    MouseArea {
        id: resizer
        preventStealing: true
        x: parent.width - 24
        y: parent.height - 24
        width: 24
        height: 24
        visible: tile.editing && !tile.previewOnly
        cursorShape: Qt.SizeFDiagCursor
        property point start
        property string pending: ""
        onPressed: event => {
            start = mapToItem(null, event.x, event.y);
            pending = tile.shape;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            const p = mapToItem(null, event.x, event.y);
            const unit = tile.shape === "circle" ? tile.width : tile.shape === "wide" ? (tile.width - 24) / 4 : (tile.width - 8) / 2;
            pending = Layout.resizeShape(tile.width + p.x - start.x, tile.height + p.y - start.y, unit);
        }
        onReleased: {
            const next = pending;
            Qt.callLater(() => tile.resizeRequested(next));
        }
        onCanceled: pending = ""
        Text {
            anchors.centerIn: parent
            text: "open_in_full"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 14
            color: Theme.muted
        }
        ToolTip.visible: pressed
        ToolTip.text: pending
    }
    ChoiceChip {
        x: parent.width - 22
        y: 2
        width: 20
        height: 20
        text: "−"
        leftPadding: 0
        rightPadding: 0
        visible: tile.editing && !tile.previewOnly
        onClicked: tile.removed()
    }
}
