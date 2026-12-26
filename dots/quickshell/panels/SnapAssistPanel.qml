pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "SnapLogic.js" as Snap
import "SnapAssistLogic.js" as Assist

PanelWindow {
    id: panel
    required property var state
    required property string outputName
    readonly property var context: state.assist
    readonly property var availableArea: Snap.area(state.monitorData, AppearanceSettings.snapFlush, state.insets)
    property int highlighted: 0
    property bool revealed: false
    WlrLayershell.namespace: "quickshell-snap-assist"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: context !== null && context.monitor === outputName && (!state.automaticPlacement || state.error.length > 0)
    onVisibleChanged: {
        revealed = visible;
        if (!visible)
            return;
        highlighted = 0;
        keyboard.forceActiveFocus();
    }
    onContextChanged: highlighted = 0

    // Only the unfilled zones have a material. Already placed windows stay visible.
    MouseArea {
        anchors.fill: parent
        onClicked: panel.state.dismissAssist()
    }
    Item {
        id: keyboard
        focus: true
        Keys.onEscapePressed: panel.state.dismissAssist()
        Keys.onPressed: event => {
            const count = panel.state.candidates.length;
            if (!count || panel.state.busy)
                return;
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                panel.state.placeWindow(panel.state.candidates[panel.highlighted]);
            } else if ([Qt.Key_Tab, Qt.Key_Right, Qt.Key_Down, Qt.Key_Left, Qt.Key_Up].includes(event.key)) {
                const backwards = event.key === Qt.Key_Left || event.key === Qt.Key_Up || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier));
                panel.highlighted = (panel.highlighted + (backwards ? count - 1 : 1)) % count;
            } else {
                return;
            }
            event.accepted = true;
        }
    }
    Repeater {
        model: panel.state.zones
        GlassSurface {
            id: zone
            required property var modelData
            required property int index
            readonly property bool chosen: panel.state.activeSlot === index
            readonly property var box: Snap.zoneBox(modelData, panel.availableArea.width, panel.availableArea.height, AppearanceSettings.snapFlush ? 0 : 12)
            x: panel.availableArea.x + box.x
            y: panel.availableArea.y + box.y
            width: box.width
            height: box.height
            // Clear while its window arrives.
            readonly property bool filling: panel.state.filling.some(rect => Assist.overlap(rect, modelData))
            opacity: panel.revealed && !filling ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: zone.filling ? 90 : 180; easing.type: Easing.OutCubic } }
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
            color: Theme.alpha(Theme.surface, chosen ? 0.76 : 0.48)
            border.color: chosen ? Theme.alpha(Theme.text, 0.3) : Appearance.hairline
            MouseArea {
                anchors.fill: parent
                enabled: !panel.state.busy
                onClicked: panel.state.activeSlot = zone.index
            }
            Loader {
                anchors.fill: parent
                active: panel.visible && zone.chosen
                sourceComponent: Flickable {
                    id: choices
                    readonly property var arrangement: Assist.thumbnails(panel.state.candidates.length, width, height)
                    contentWidth: width
                    contentHeight: arrangement.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    Repeater {
                        // Closing a window must take only its own thumbnail: making them all again captures
                        // others that may be closing too, which breaks the Wayland connection.
                        model: ScriptModel {
                            values: panel.state.candidates
                            objectProp: "address"
                        }
                        Rectangle {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property var box: choices.arrangement.boxes[index] || ({x: 0, y: 0, width: 1, height: 1})
                            readonly property var toplevel: Hyprland.toplevels.values.find(w => w.address.replace(/^0x/, "") === modelData.address.replace(/^0x/, "") && w.lastIpcObject.pid === modelData.expectedPid && parseInt(w.lastIpcObject.stableId, 16) === modelData.stableId)
                            readonly property bool selected: hover.containsMouse || panel.highlighted === index
                            x: box.x
                            y: box.y
                            width: box.width
                            height: box.height
                            radius: DesktopStyle.i3 ? 0 : 8
                            color: tile.selected ? Appearance.selection : Appearance.control
                            border.width: 0
                            border.color: tile.selected ? Theme.accent : Appearance.hairline
                            opacity: panel.state.busy ? 0.65 : 1
                            Accessible.role: Accessible.Button
                            Accessible.name: Language.t("Colocar ") + (modelData.title || panel.state.appName(modelData)) + " en esta zona"
                            Accessible.onPressAction: panel.state.placeWindow(modelData)
                            AppIcon {
                                x: 10
                                y: 9
                                width: 16
                                height: 16
                                iconSource: panel.state.icon(tile.modelData)
                            }
                            Text {
                                x: 33
                                y: 8
                                width: parent.width - 43
                                height: 18
                                text: tile.modelData.title || panel.state.appName(tile.modelData)
                                textFormat: Text.PlainText
                                color: Theme.text
                                font.family: Appearance.uiFont
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            Item {
                                x: 6
                                y: 32
                                width: parent.width - 12
                                height: parent.height - 38
                                ScreencopyView {
                                    id: preview
                                    readonly property real ratio: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.6
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width, parent.height * ratio)
                                    height: width / ratio
                                    captureSource: tile.toplevel?.wayland || null
                                    live: false
                                    paintCursor: false
                                }
                                AppIcon {
                                    anchors.centerIn: parent
                                    width: 48
                                    height: 48
                                    visible: !preview.hasContent
                                    iconSource: panel.state.icon(tile.modelData)
                                }
                            }
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !panel.state.busy
                                cursorShape: Qt.PointingHandCursor
                                onEntered: panel.highlighted = tile.index
                                onClicked: panel.state.placeWindow(tile.modelData)
                            }
                            Connections {
                                target: panel
                                function onHighlightedChanged() {
                                    if (panel.highlighted === tile.index) {
                                        if (tile.y < choices.contentY)
                                            choices.contentY = tile.y;
                                        else if (tile.y + tile.height > choices.contentY + choices.height)
                                            choices.contentY = tile.y + tile.height - choices.height;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Text {
        x: panel.availableArea.x + 16
        y: panel.availableArea.y + panel.availableArea.height - height - 16
        width: panel.availableArea.width - 32
        visible: panel.state.error.length > 0
        text: panel.state.error
        textFormat: Text.PlainText
        color: Theme.red
        font.family: Appearance.uiFont
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
}
