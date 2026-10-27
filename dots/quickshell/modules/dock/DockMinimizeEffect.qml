pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Window
import "../../core"
import "../../services/DockAnimation.js" as Geometry

// One claimed output and one GPU snapshot per operation, in either direction.
PanelWindow {
    id: panel
    required property var dockWindow
    required property var state
    required property string outputName
    property bool performing: false
    property bool targetReady: false
    property bool decorationReady: false
    property var decoration: null
    property rect clientRect: Qt.rect(0, 0, 1, 1)
    property bool restoring: false
    property var window: null
    property int token: 0
    property rect startRect: Qt.rect(0, 0, 1, 1)
    property rect endRect: Qt.rect(0, 0, 1, 1)
    WlrLayershell.namespace: "quickshell-dock-genie-" + outputName
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: dockWindow.screen.width
    implicitHeight: dockWindow.screen.height
    color: "transparent"
    mask: Region {}
    visible: performing

    function reset() {
        performing = false;
        targetReady = false;
        decorationReady = false;
        decoration = null;
        decorationReader.running = false;
        decorationReader.reply = "";
        dockWindow.pendingThumbnail = null;
        window = null;
        token = 0;
    }
    function prepare(window, token, restoring, anchor) {
        const monitor = dockWindow.monitor?.lastIpcObject;
        if (!monitor || monitor.name !== outputName || screen?.name !== outputName || !dockWindow.visible || dockWindow.fullscreenOnScreen || dockWindow.dragging)
            return;
        const rect = Geometry.localRect(window.lastIpcObject, monitor);
        if (!rect || !state.claimAnimation(token, outputName))
            return;
        dockWindow.closeMenusForMinimize();
        // Bind the intended output again before mapping the transient surface.
        // A hidden backing window may have been recreated on Qt's primary screen.
        panel.screen = Quickshell.screens.find(s => s.name === outputName) || dockWindow.screen;
        panel.restoring = restoring;
        panel.clientRect = Qt.rect(rect.x, rect.y, rect.width, rect.height);
        panel.startRect = panel.clientRect;
        panel.window = window;
        panel.token = token;
        panel.performing = true;
        const client = window.lastIpcObject;
        decorationReader.requestToken = token;
        decorationReader.reply = "";
        decorationReader.command = ["hyprctl", "repl",
            "return (hl.plugin and hl.plugin.quickshell_snap and hl.plugin.quickshell_snap.dock_decoration) and hl.plugin.quickshell_snap.dock_decoration("
            + JSON.stringify(state.windowAddress(window)) + "," + Number(client.pid) + "," + parseInt(client.stableId, 16) + ") or '{}'" ];
        decorationReader.running = true;
        if (!restoring)
            dockWindow.pendingThumbnail = state.minimizedItem(window);
        // Let the repeater create the reserved thumbnail before measuring it.
        Qt.callLater(() => panel.placeTarget(token, anchor));
    }
    function placeTarget(token, anchor) {
        if (!performing || panel.token !== token || !state.preparing || state.minimizeSerial !== token)
            return;
        const monitor = dockWindow.monitor?.lastIpcObject;
        const target = dockWindow.minimizeTarget(window, anchor, restoring);
        if (!monitor || !target) {
            state.runPrepared(token, false);
            reset();
            return;
        }
        endRect = Qt.rect(target.x - monitor.x, target.y - monitor.y, target.width, target.height);
        targetReady = true;
    }
    Process {
        id: decorationReader
        property int requestToken: 0
        property string reply: ""
        stdout: StdioCollector { onStreamFinished: decorationReader.reply = text }
        onExited: (code, status) => {
            if (!panel.performing || !panel.state.preparing || panel.token !== requestToken)
                return;
            let value = null;
            if (code === 0) {
                try {
                    const data = JSON.parse(reply);
                    const monitor = panel.dockWindow.monitor?.lastIpcObject;
                    const current = Geometry.localRect(data.client, monitor);
                    if (data.client && (!current || (!panel.restoring && data.client.monitor !== monitor?.id))) {
                        panel.state.runPrepared(requestToken, false);
                        panel.reset();
                        return;
                    }
                    if (current)
                        panel.clientRect = Qt.rect(current.x, current.y, current.width, current.height);
                    value = Geometry.decorationData(data.decoration);
                } catch (e) {}
            }
            panel.decoration = value;
            const rect = Geometry.frameRect(panel.clientRect, value);
            panel.startRect = Qt.rect(rect.x, rect.y, rect.width, rect.height);
            panel.decorationReady = true;
        }
    }
    Connections {
        target: panel.state
        function onPrepareMinimize(window, token) {
            const monitor = panel.dockWindow.monitor?.lastIpcObject;
            if (monitor && window.lastIpcObject.monitor === monitor.id)
                panel.prepare(window, token, false, null);
        }
        function onPrepareRestore(window, record, token, anchor) {
            const output = Geometry.restoreOutput(record, window.lastIpcObject,
                Hyprland.workspaces.values, Hyprland.monitors.values);
            if (output === panel.outputName)
                panel.prepare(window, token, true, anchor);
        }
        function onMinimizeCommitted(token, success) {
            if (token !== panel.token || !panel.performing || panel.restoring)
                return;
            if (success && view.item)
                view.item.commit();
            else
                panel.state.finishAnimation(token);
        }
        function onRestoreCommitted(token, success, geometry) {
            if (token !== panel.token || !panel.performing || !panel.restoring)
                return;
            const monitor = panel.dockWindow.monitor?.lastIpcObject;
            const rect = Geometry.localRect(geometry, monitor);
            if (success && geometry?.monitor === monitor?.id && rect && view.item) {
                panel.clientRect = Qt.rect(rect.x, rect.y, rect.width, rect.height);
                const decorated = Geometry.frameRect(panel.clientRect, panel.decoration);
                panel.startRect = Qt.rect(decorated.x, decorated.y, decorated.width, decorated.height);
                view.item.commit();
            } else {
                panel.state.finishAnimation(token);
            }
        }
        function onPreparingChanged() {
            if (!panel.state.preparing && panel.performing && panel.state.animationToken !== panel.token)
                panel.reset();
        }
        function onAnimationTokenChanged() {
            if (!panel.state.animationToken && panel.performing && !panel.state.preparing)
                panel.reset();
        }
    }
    Loader {
        id: view
        anchors.fill: parent
        active: panel.performing && panel.targetReady && panel.decorationReady && panel.backingWindowVisible
        sourceComponent: Item {
            id: scene
            // The native surface and scissor are both limited to this output.
            clip: true
            property bool capturePending: false
            function prepareSnapshot() {
                if (capturePending || !frame.hasContent || (titlebar.visible && titlebar.status !== Image.Ready))
                    return;
                if (warp.status === ShaderEffect.Error) {
                    panel.state.runPrepared(panel.token, false);
                    return;
                }
                capturePending = true;
                snapshot.scheduleUpdate();
            }
            function commit() {
                // The same immutable texture covers the handoff and motion.
                handoff.commit();
            }
            DockHandoff {
                id: handoff
                onRequestFrame: scene.Window.window?.update()
                onReady: {
                    if (panel.state.preparing && panel.state.minimizeSerial === panel.token)
                        panel.state.runPrepared(panel.token, true);
                }
                onAnimate: lamp.start()
            }
            Connections {
                target: scene.Window.window
                function onFrameSwapped() { handoff.frameSwapped(); }
            }
            Item {
                id: composition
                width: panel.startRect.width
                height: panel.startRect.height
                ScreencopyView {
                    id: frame
                    x: panel.clientRect.x - panel.startRect.x
                    y: panel.clientRect.y - panel.startRect.y
                    width: panel.clientRect.width
                    height: panel.clientRect.height
                    captureSource: panel.window?.wayland || null
                    live: false
                    paintCursor: false
                    onHasContentChanged: if (hasContent)
                        Qt.callLater(scene.prepareSnapshot)
                }
                Image {
                    id: titlebar
                    x: panel.clientRect.x + (panel.decoration?.x || 0) - panel.startRect.x
                    y: panel.clientRect.y + (panel.decoration?.y || 0) - panel.startRect.y
                    width: panel.decoration?.width || 0
                    height: panel.decoration?.height || 0
                    source: panel.decoration?.image || ""
                    visible: !!panel.decoration
                    cache: false
                    asynchronous: false
                    onStatusChanged: if (status === Image.Ready)
                        Qt.callLater(scene.prepareSnapshot)
                }
            }
            ShaderEffectSource {
                id: snapshot
                // ShaderEffectSource also draws its texture as an ordinary item
                // unless hidden, even when hideSource hides the input item.
                visible: false
                sourceItem: composition
                hideSource: true
                live: false
                smooth: true
                onScheduledUpdateCompleted: if (scene.capturePending) {
                    handoff.captured();
                }
            }
            ShaderEffect {
                id: warp
                anchors.fill: parent
                property var source: snapshot
                property real progress: panel.restoring ? 1 : 0
                property real edge: DockConfig.position === "bottom" ? 0 : DockConfig.position === "left" ? 1 : 2
                property rect sourceRect: panel.startRect
                property rect targetRect: panel.endRect
                mesh: GridMesh { resolution: Qt.size(32, 64) }
                vertexShader: Quickshell.shellPath("assets/shaders/dock-genie.vert.qsb")
                fragmentShader: Quickshell.shellPath("assets/shaders/dock-genie.frag.qsb")
                // Mask on the GPU instead of hiding the texture consumer,
                // so capture continues while no preview is being displayed.
                property real contentOpacity: handoff.textureReady ? 1 : 0
                visible: frame.hasContent || handoff.textureReady
            }
            NumberAnimation {
                id: lamp
                target: warp
                property: "progress"
                from: panel.restoring ? 1 : 0
                to: panel.restoring ? 0 : 1
                duration: panel.restoring ? 420 : 540
                easing.type: Easing.InOutSine
                onFinished: {
                    handoff.finish();
                    panel.state.finishAnimation(panel.token);
                }
            }
        }
    }
}
