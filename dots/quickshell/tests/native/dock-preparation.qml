pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Window
import "../../modules/dock" as Dock

// Native regression: an alpha-zero dock layer must still publish GPU buffers.
// No application is captured, no input is accepted, and the shader is transparent.
ShellRoot {
    id: root
    property int completed: 0
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "quickshell-dock-genie-" + modelData.name
            mask: Region {}
            Item {
                id: scene
                anchors.fill: parent
                Dock.DockHandoff {
                    id: handoff
                    onRequestFrame: scene.Window.window?.update()
                    onReady: {
                        console.log("DOCK_PREPARED", panel.modelData.name);
                        if (++root.completed === Quickshell.screens.length)
                            Qt.callLater(Qt.quit);
                    }
                }
                Connections {
                    target: scene.Window.window
                    function onFrameSwapped() { handoff.frameSwapped(); }
                }
                Rectangle { id: source; width: 8; height: 8; color: "red" }
                ShaderEffectSource {
                    id: snapshot
                    sourceItem: source
                    visible: false
                    hideSource: true
                    live: false
                    Component.onCompleted: Qt.callLater(scheduleUpdate)
                    onScheduledUpdateCompleted: handoff.captured()
                }
                ShaderEffect {
                    anchors.fill: parent
                    property var source: snapshot
                    property real progress: 0
                    property real edge: 0
                    property rect sourceRect: Qt.rect(0, 0, 8, 8)
                    property rect targetRect: Qt.rect(0, 0, 8, 8)
                    property real contentOpacity: 0
                    vertexShader: Qt.resolvedUrl("../../assets/shaders/dock-genie.vert.qsb")
                    fragmentShader: Qt.resolvedUrl("../../assets/shaders/dock-genie.frag.qsb")
                }
            }
        }
    }
    Timer {
        interval: 2000
        running: true
        onTriggered: {
            console.log("DOCK_PREPARE_TIMEOUT", root.completed);
            Qt.quit();
        }
    }
}
