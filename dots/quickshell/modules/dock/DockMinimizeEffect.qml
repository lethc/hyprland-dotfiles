pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"

// Temporary, input-transparent GPU snapshot; the real window is parked by the
// existing guarded adapter. No compositor plugin or desktop screenshot needed.
PanelWindow {
    id: panel
    required property var dockWindow
    required property var state
    required property string outputName
    property bool performing: false
    property var window: null
    property int token: 0
    property rect startRect: Qt.rect(0, 0, 1, 1)
    property rect endRect: Qt.rect(0, 0, 1, 1)
    WlrLayershell.namespace: "quickshell-dock-genie"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    visible: performing

    function finish() {
        const finished = token;
        performing = false;
        window = null;
        token = 0;
        if (finished)
            state.finishAnimation(finished);
    }
    Connections {
        target: panel.state
        function onPrepareMinimize(window, token) {
            const client = window.lastIpcObject;
            const monitor = panel.dockWindow.monitor?.lastIpcObject;
            if (!monitor || client.monitor !== monitor.id || !panel.dockWindow.visible || panel.dockWindow.fullscreenOnScreen)
                return;
            const target = panel.dockWindow.minimizeTarget(window);
            if (!target)
                return;
            panel.dockWindow.closeMenusForMinimize();
            panel.startRect = Qt.rect(client.at[0] - monitor.x, client.at[1] - monitor.y, client.size[0], client.size[1]);
            panel.endRect = Qt.rect(target.x - monitor.x, target.y - monitor.y, target.width, target.height);
            panel.window = window;
            panel.token = token;
            panel.performing = true;
        }
        function onMinimizeCommitted(token, success) {
            if (token !== panel.token || !panel.performing)
                return;
            if (success && view.item)
                view.item.commit();
            else
                panel.finish();
        }
        function onPreparingChanged() {
            if (!panel.state.preparing && panel.performing && panel.state.animationToken !== panel.token)
                panel.finish();
        }
        function onAnimationTokenChanged() {
            if (!panel.state.animationToken && panel.performing && !panel.state.preparing)
                panel.finish();
        }
    }
    Loader {
        id: view
        anchors.fill: parent
        active: panel.performing
        sourceComponent: Item {
            id: scene
            property bool waiting: true
            function commit() {
                waiting = false;
                lamp.start();
            }
            ScreencopyView {
                id: frame
                width: panel.startRect.width
                height: panel.startRect.height
                captureSource: panel.window?.wayland || null
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent)
                    ready.restart()
            }
            ShaderEffectSource {
                id: snapshot
                sourceItem: frame
                hideSource: true
                live: scene.waiting
                smooth: true
            }
            ShaderEffect {
                id: warp
                anchors.fill: parent
                property var source: snapshot
                property real progress: 0
                property real edge: DockConfig.position === "bottom" ? 0 : DockConfig.position === "left" ? 1 : 2
                property rect sourceRect: panel.startRect
                property rect targetRect: panel.endRect
                mesh: GridMesh { resolution: Qt.size(32, 64) }
                vertexShader: Quickshell.shellPath("assets/shaders/dock-genie.vert.qsb")
                fragmentShader: Quickshell.shellPath("assets/shaders/dock-genie.frag.qsb")
                visible: frame.hasContent
            }
            Timer {
                id: ready
                interval: 32
                onTriggered: {
                    if (!panel.state.preparing || panel.state.minimizeSerial !== panel.token)
                        return;
                    const usable = frame.hasContent && warp.status !== ShaderEffect.Error;
                    panel.state.runPrepared(panel.token, usable);
                }
            }
            NumberAnimation {
                id: lamp
                target: warp
                property: "progress"
                from: 0
                to: 1
                duration: 540
                easing.type: Easing.InOutSine
                onFinished: panel.finish()
            }
        }
    }
}
