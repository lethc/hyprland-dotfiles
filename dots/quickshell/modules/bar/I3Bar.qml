pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../core/BarDefaults.js" as Defaults
import "../../services"
import "../../widgets"
import "I3Logic.js" as I3

// i3bar look: workspace buttons on the left, an i3status line and the tray
// on the right, in i3wm's stock colours and a small monospace font. The status
// blocks and the tray icons are one row whose order can be changed while the bar
// is unlocked ("Editar la barra…"), saved as `i3Order` in BarLayout.
Rectangle {
    id: root

    required property var barWindow
    // Shared DesktopState: the same audio status and commands as other styles.
    property var desktop: null
    // Shared AudioCaptureState: who records audio.
    property var capture: null
    // Shared ScreenRecorderState.
    property var recorder: null
    readonly property var colors: DesktopStyle.i3Colors
    readonly property string output: barWindow.screen?.name ?? ""
    readonly property bool monitorFocused: barWindow.isFocused

    signal workspaceRequested(string name)
    signal statusRequested(string module, var item)
    signal trayMenuRequested(var item, real positionX)

    color: colors.background

    // The poller sends a new array every second; the slots follow these keys, which
    // only change when a block appears or goes, so a drag is never rebuilt under the pointer.
    property var blockKeys: []
    function syncBlockKeys() {
        const next = I3.blockKeys(I3StatusState.blocks);
        if (next.join("\n") !== blockKeys.join("\n"))
            blockKeys = next;
    }
    Connections {
        target: I3StatusState
        function onBlocksChanged() {
            root.syncBlockKeys();
        }
    }
    Component.onCompleted: syncBlockKeys()

    readonly property var trayItems: SystemTray.items.values
    readonly property var trayKeys: trayItems.map((item, index) => Defaults.trayHidden(item) ? "" : Defaults.trayKey(trayItems, index)).filter(key => key)
    // Blocks first, then the tray, as i3bar draws them; the saved order wins.
    readonly property var defaultKeys: blockKeys.concat(trayKeys)
    readonly property var savedKeys: BarLayout.arrange(defaultKeys, "i3", output)
    readonly property string recordingKey: "i3:" + Defaults.recording
    readonly property string recorderKey: "i3:screen-recorder"
    readonly property var orderedKeys: (recorder?.active ? [recorderKey] : []).concat(Defaults.withRecording(savedKeys, !!capture?.recording, "i3:volume", trayKeys, recordingKey))
    function columnFor(key) {
        return Math.max(0, orderedKeys.indexOf(key));
    }
    function previousKey(key) {
        const index = orderedKeys.indexOf(key);
        return index > 0 ? orderedKeys[index - 1] : "";
    }
    function gapBefore(key) {
        return I3.gap(previousKey(key), key);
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

    // Status blocks and tray icons as one row, anchored to the right edge.
    GridLayout {
        id: right
        objectName: "i3-status"
        // The slots read the window to start a control drag; this row is their surface.
        property var barWindow: root.barWindow
        anchors.right: parent.right
        anchors.rightMargin: root.orderedKeys.length && !I3.isBlock(root.orderedKeys[root.orderedKeys.length - 1]) ? 8 : 4
        anchors.verticalCenter: parent.verticalCenter
        columns: Math.max(1, root.orderedKeys.length)
        rows: 1
        columnSpacing: 0
        rowSpacing: 0
        height: Appearance.barControlHeight

        function drop(key, positionX) {
            const candidates = children.filter(child => child.reorderKey !== undefined && child.reorderKey !== key && !child.fixed && child.visible).sort((a, b) => a.x - b.x);
            const next = candidates.find(child => positionX < child.x + child.width / 2);
            const before = next ? next.reorderKey : "";
            // Keep the object holding the pointer grab alive until release finishes.
            Qt.callLater(() => BarLayout.move(key, before, root.savedKeys, "i3", root.output));
        }

        Repeater {
            model: root.blockKeys

            BarReorderItem {
                id: blockSlot
                required property string modelData
                reorderKey: modelData
                column: root.columnFor(reorderKey)
                reorderSurface: right
                Layout.leftMargin: root.gapBefore(reorderKey)
                onDropped: (key, positionX) => right.drop(key, positionX)
                control: I3Block {
                    colors: root.colors
                    desktop: root.desktop
                    info: I3.blockFor(I3StatusState.blocks, blockSlot.modelData)
                    separated: I3.isBlock(root.previousKey(blockSlot.modelData))
                    onStatusRequested: (module, item) => root.statusRequested(module, item)
                }
            }
        }

        // Only while the screen is recorded, before everything; a click stops it.
        BarReorderItem {
            reorderKey: root.recorderKey
            fixed: true
            visible: !!root.recorder?.active
            column: root.columnFor(reorderKey)
            reorderSurface: right
            Layout.leftMargin: root.gapBefore(reorderKey)
            control: I3Block {
                colors: root.colors
                info: ({name: "screen-recorder", text: (root.recorder?.paused ? "‖ " : "■ ") + (root.recorder?.running ? root.recorder.time : "…"), color: root.recorder?.paused ? "degraded" : "bad"})
                onStatusRequested: (module, item) => root.statusRequested(module, item)
            }
        }

        // Only while something records audio, always beside the volume.
        BarReorderItem {
            reorderKey: root.recordingKey
            fixed: true
            visible: !!root.capture?.recording
            column: root.columnFor(reorderKey)
            reorderSurface: right
            Layout.leftMargin: root.gapBefore(reorderKey)
            control: I3Block {
                colors: root.colors
                info: ({name: Defaults.recording, text: "● REC", color: "good"})
                separated: I3.isBlock(root.previousKey(root.recordingKey))
                onStatusRequested: (module, item) => root.statusRequested(module, item)
                SequentialAnimation on opacity {
                    running: !!root.capture?.recording
                    loops: Animation.Infinite
                    NumberAnimation { to: .35; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                }
            }
        }

        Repeater {
            model: SystemTray.items

            BarReorderItem {
                id: traySlot
                required property var modelData
                required property int index
                visible: !Defaults.trayHidden(modelData)
                reorderKey: Defaults.trayKey(SystemTray.items.values, index)
                column: root.columnFor(reorderKey)
                reorderSurface: right
                Layout.leftMargin: root.gapBefore(reorderKey)
                onDropped: (key, positionX) => right.drop(key, positionX)
                control: I3TrayIcon {
                    item: traySlot.modelData
                    barWindow: root.barWindow
                    onMenuRequested: (item, positionX) => root.trayMenuRequested(item, positionX)
                }
            }
        }
    }
}
