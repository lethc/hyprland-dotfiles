pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

Item {
    id: viewer
    property url source
    property real zoom: 1
    readonly property bool ready: picture.status === Image.Ready
    readonly property real fitScale: ready ? Math.min(view.width / picture.sourceSize.width, view.height / picture.sourceSize.height) : 1
    readonly property real imageWidth: ready ? picture.sourceSize.width * fitScale * zoom : 0
    readonly property real imageHeight: ready ? picture.sourceSize.height * fitScale * zoom : 0

    function reset() {
        zoom = 1;
        view.contentX = 0;
        view.contentY = 0;
    }
    function setZoom(value, x = view.width / 2, y = view.height / 2) {
        if (!ready) return;
        const next = Math.max(1, Math.min(8, value));
        const ratio = next / zoom;
        const px = (view.contentX + x - Math.max(0, (view.width-imageWidth)/2)) * ratio;
        const py = (view.contentY + y - Math.max(0, (view.height-imageHeight)/2)) * ratio;
        zoom = next;
        view.contentX = Math.max(0, Math.min(view.contentWidth-view.width, px + Math.max(0, (view.width-imageWidth)/2) - x));
        view.contentY = Math.max(0, Math.min(view.contentHeight-view.height, py + Math.max(0, (view.height-imageHeight)/2) - y));
    }
    function wheelZoom(delta, inverted, x, y) {
        // Wheel-up always enlarges, independent of the system's natural scrolling.
        const direction = inverted ? -delta : delta;
        if (direction) setZoom(zoom * Math.pow(1.2, direction / 120), x, y);
    }
    onSourceChanged: reset()
    onVisibleChanged: if (!visible) reset()
    onWidthChanged: reset()
    onHeightChanged: reset()
    Flickable {
        id: view
        objectName: "image-preview-viewport"
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: controls.top; bottomMargin: 6 }
        clip: true
        contentWidth: Math.max(width, viewer.imageWidth)
        contentHeight: Math.max(height, viewer.imageHeight)
        interactive: viewer.zoom > 1
        boundsBehavior: Flickable.StopAtBounds
        Image {
            id: picture
            objectName: "image-preview-picture"
            x: Math.max(0, (view.width-width)/2)
            y: Math.max(0, (view.height-height)/2)
            width: viewer.imageWidth
            height: viewer.imageHeight
            source: viewer.source
            asynchronous: true
            // Keep the original resolution for zoom; Qt's image allocation limit still applies.
            fillMode: Image.PreserveAspectFit
            onStatusChanged: if (status === Image.Ready) viewer.reset()
        }
    }
    Item {
        anchors.fill: view
        WheelHandler {
            target: null
            onWheel: event => {
                const delta = event.angleDelta.y || event.angleDelta.x;
                viewer.wheelZoom(delta, event.inverted, event.x, event.y);
                event.accepted = true;
            }
        }
        HoverHandler { cursorShape: !viewer.ready ? Qt.ArrowCursor : viewer.zoom > 1 ? (view.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor }
    }
    Row {
        id: controls
        objectName: "image-preview-controls"
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        spacing: 6
        height: 26
        DesktopButton {
            objectName: "image-zoom-out"
            text: "−"; width: 28; enabled: viewer.ready && viewer.zoom > 1
            focusPolicy: Qt.NoFocus
            onClicked: viewer.setZoom(viewer.zoom / 1.25)
            Accessible.name: Language.tr("Reducir imagen", "Zoom out")
        }
        Text {
            width: 42; height: 26
            text: Math.round(viewer.zoom * 100) + "%"
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            color: Theme.muted; font.family: "Google Sans Flex"; font.pixelSize: 11
        }
        DesktopButton {
            objectName: "image-zoom-in"
            text: "+"; width: 28; enabled: viewer.ready && viewer.zoom < 8
            focusPolicy: Qt.NoFocus
            onClicked: viewer.setZoom(viewer.zoom * 1.25)
            Accessible.name: Language.tr("Ampliar imagen", "Zoom in")
        }
        DesktopButton {
            objectName: "image-zoom-fit"
            text: Language.tr("Ajustar", "Fit"); enabled: viewer.ready
            focusPolicy: Qt.NoFocus
            onClicked: viewer.reset()
        }
    }
}
