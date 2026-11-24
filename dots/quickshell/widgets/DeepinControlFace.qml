pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Rectangle {
    id: face
    objectName: "deepin-control-face"
    required property var info
    required property string shape
    readonly property bool small: shape === "circle"
    readonly property bool busy: level.pressed || details.down || play.down || previous.down || next.down
    signal triggered
    signal detailsRequested
    signal valueCommitted(real value)
    signal mediaCommand(string command)
    radius: DesktopStyle.i3 ? 0 : 8
    clip: true
    color: Appearance.control
    border.width: 1
    border.color: Theme.alpha(Theme.text, Appearance.light ? .10 : .12)
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: face.triggered()
    }
    Image {
        id: art
        x: face.small ? (parent.width - width) / 2 : 12
        y: face.info.slider ? 0 : 10
        width: face.small ? 26 : 30
        height: width
        source: face.info.artwork || face.info.iconSource || ""
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
        visible: source.toString().length > 0 && !face.info.slider
    }
    Text {
        x: face.small ? 0 : 12
        y: face.info.slider ? (parent.height - height) / 2 : 10
        width: face.small ? parent.width : 28
        height: 28
        horizontalAlignment: Text.AlignHCenter
        text: face.info.icon || "widgets"
        visible: !art.visible
        font.family: "Material Symbols Rounded"
        font.pixelSize: face.info.slider ? 22 : 26
        color: face.info.active?Theme.accent:Theme.text
    }
    Text {
        x: face.small ? 4 : 48
        y: face.small ? parent.height - 24 : 10
        height: face.small ? 22 : 18
        width: face.small ? parent.width - 8 : parent.width - x - (face.info.details ? 28 : 8)
        visible: !face.info.slider
        text: face.info.name || ""
        textFormat: Text.PlainText
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: face.small ? 9 : 12
        font.bold: !face.small
        horizontalAlignment: face.small ? Text.AlignHCenter : Text.AlignLeft
        maximumLineCount: face.small ? 2 : 1
        wrapMode: face.small ? Text.Wrap : Text.NoWrap
        elide: Text.ElideRight
    }
    Text {
        x: 48
        y: 30
        width: parent.width - x - 26
        visible: !face.small && !face.info.slider
        text: face.info.subtitle || ""
        color: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 10
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    Slider {
        id: level
        objectName: "deepin-control-slider"
        x: 46
        y: (parent.height - height) / 2
        width: parent.width - x - 48
        height: 26
        visible: !!face.info.slider
        enabled: face.info.enabled !== false
        from: face.info.minimum || 0
        to: 100
        Binding {
            target: level
            property: "value"
            value: Number(face.info.value || 0)
            when: !level.pressed
            restoreMode: Binding.RestoreNone
        }
        onPressedChanged: if (!pressed)
            face.valueCommitted(value)
        background: Rectangle {
            x: level.leftPadding
            y: level.topPadding + level.availableHeight / 2 - 2
            width: level.availableWidth
            height: 4
            radius: DesktopStyle.i3 ? 0 : 2
            color: Theme.alpha(Theme.text, .18)
            Rectangle {
                width: parent.width * level.visualPosition
                height: 4
                radius: DesktopStyle.i3 ? 0 : 2
                color: Theme.text
            }
        }
        handle: Rectangle {
            x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
            y: level.topPadding + level.availableHeight / 2 - height / 2
            width: 18
            height: 18
            radius: DesktopStyle.i3 ? 0 : 9
            color: Theme.text
        }
    }
    DesktopButton {
        id: details
        visible: !!face.info.details
        x: parent.width - width - 7
        y: (parent.height - height) / 2
        width: 26
        height: 26
        text: face.info.slider ? "›" : "›"
        flat: !face.info.slider
        onClicked: face.detailsRequested()
    }
    Row {
        visible: !!face.info.media
        x: 12
        y: parent.height - height - 10
        spacing: 8
        DesktopButton {
            id: previous
            width: 30
            text: "⏮"
            enabled: !!face.info.canPrevious
            onClicked: face.mediaCommand("previous")
        }
        DesktopButton {
            id: play
            width: 30
            text: face.info.playing ? "⏸" : "▶"
            enabled: !!face.info.canToggle
            onClicked: face.mediaCommand("toggle")
        }
        DesktopButton {
            id: next
            width: 30
            text: "⏭"
            enabled: !!face.info.canNext
            onClicked: face.mediaCommand("next")
        }
    }
}
