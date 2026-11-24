pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "../services/AudioMixerLogic.js" as Logic

Rectangle {
    id: row
    property string caption: ""
    property string iconSource: ""
    property var nodes: []
    property bool expandable: false
    property bool expanded: false
    property bool streamControl: false
    // Overrides the app/stream mute tooltip (the system volume row).
    property string muteTooltip: ""
    // True for the system volume row: `nodes` is the output device.
    property bool device: false
    // A Material symbol instead of an app icon, for the system volume row.
    property string symbol: ""
    signal expansionRequested
    readonly property int percentage: Logic.percentage(nodes, device)
    readonly property bool muted: Logic.allMuted(nodes, device)
    implicitHeight: 65
    height: 65
    radius: DesktopStyle.i3 ? 0 : 12
    color: Appearance.control
    AppIcon {
        x: 9
        y: 9
        width: 20
        height: 20
        visible: !row.streamControl && !row.symbol
        iconSource: row.iconSource
    }
    Text {
        x: 9
        y: 9
        width: 20
        height: 20
        visible: !!row.symbol
        text: row.symbol
        color: row.muted ? Theme.muted : Theme.accent
        font.family: "Material Symbols Rounded"
        font.pixelSize: 20
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Text {
        x: row.streamControl ? 10 : 37
        y: 10
        width: parent.width - x - (row.expandable ? 117 : 91)
        text: row.caption
        textFormat: Text.PlainText
        elide: Text.ElideRight
        HoverHandler {
            id: titleHover
        }
        ToolTip.visible: titleHover.hovered && truncated
        ToolTip.text: row.caption
        ToolTip.delay: 600
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    Text {
        anchors.right: muteButton.left
        anchors.rightMargin: 6
        y: 11
        text: Math.round(appVolume.pressed ? appVolume.value : row.percentage) + "%"
        font.family: Appearance.uiFont
        font.pixelSize: 11
        color: row.muted ? Theme.muted : Theme.text
    }
    StatusTile {
        id: muteButton
        anchors.right: row.expandable ? expandButton.left : parent.right
        anchors.rightMargin: 5
        y: 6
        icon: row.muted ? "volume_off" : "volume_up"
        interactive: row.nodes.length > 0
        ink: row.muted ? Theme.muted : Theme.text
        tooltipText: row.muteTooltip ? row.muteTooltip : row.streamControl ? (row.muted ? Language.t("Activar este audio") : Language.t("Silenciar este audio")) : (row.muted ? Language.t("Activar audio de esta aplicación") : Language.t("Silenciar esta aplicación"))
        Accessible.name: tooltipText + " · " + row.caption
        Accessible.checkable: true
        Accessible.checked: row.muted
        activeFocusOnTab: true
        outline: activeFocus ? Theme.accent : "transparent"
        Keys.onSpacePressed: muteButton.clicked()
        Keys.onReturnPressed: muteButton.clicked()
        onClicked: Logic.toggleMute(row.nodes, row.device)
    }
    StatusTile {
        id: expandButton
        anchors.right: parent.right
        anchors.rightMargin: 5
        y: 6
        interactive: row.expandable
        visible: row.expandable
        icon: row.expanded ? "expand_less" : "expand_more"
        tooltipText: row.expanded ? Language.t("Ocultar pestañas y audio") : Language.t("Mostrar pestañas y audio")
        Accessible.name: tooltipText + " · " + row.caption
        Accessible.checkable: true
        Accessible.checked: row.expanded
        activeFocusOnTab: visible
        outline: activeFocus ? Theme.accent : "transparent"
        Keys.onSpacePressed: expandButton.clicked()
        Keys.onReturnPressed: expandButton.clicked()
        onClicked: row.expansionRequested()
    }
    Slider {
        id: appVolume
        x: 8
        y: 34
        width: parent.width - 16
        height: 24
        from: 0
        to: 100
        stepSize: 1
        enabled: row.nodes.length > 0
        Accessible.name: Language.t("Volumen de ") + row.caption
        onMoved: Logic.setPercentage(row.nodes, value, row.device)
        Binding {
            target: appVolume
            property: "value"
            value: row.percentage
            when: !appVolume.pressed
        }
        background: Rectangle {
            x: appVolume.leftPadding
            y: (appVolume.height - height) / 2
            width: appVolume.availableWidth
            height: 5
            radius: DesktopStyle.i3 ? 0 : 3
            color: Appearance.divider
            Rectangle {
                height: parent.height
                radius: DesktopStyle.i3 ? 0 : 3
                width: appVolume.visualPosition * parent.width
                color: row.muted ? Theme.muted : Theme.accent
            }
        }
        handle: Rectangle {
            x: appVolume.leftPadding + appVolume.visualPosition * (appVolume.availableWidth - width)
            y: (appVolume.height - height) / 2
            width: 14
            height: 14
            radius: DesktopStyle.i3 ? 0 : 7
            color: Theme.mode === "light" ? Theme.background : Theme.text
            border.color: appVolume.activeFocus ? Theme.accent : Appearance.hairline
            border.width: 1
        }
    }
}
