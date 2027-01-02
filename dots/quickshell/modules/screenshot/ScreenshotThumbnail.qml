pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../widgets"

// The capture that was just made, in a corner for a while: to open, drag, save, edit or pin it.
PanelWindow {
    id: thumbnail
    // Shared ScreenshotState.
    required property var capture
    readonly property var result: capture.result
    readonly property bool failed: !!capture.error
    readonly property bool held: hover.hovered || dragArea.drag.active
    property bool leaving: false

    screen: Quickshell.screens.find(each => each.name === capture.output) ?? Quickshell.screens[0]
    WlrLayershell.namespace: "quickshell-screenshot-thumbnail"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    anchors { right: true; bottom: true }
    margins { right: 4; bottom: DesktopStyle.bottom ? 60 : 12 }
    implicitWidth: card.width + 40
    implicitHeight: card.height + 20
    mask: Region { item: card }

    function leave() {
        leaving = true;
    }
    Timer {
        interval: thumbnail.failed ? 8000 : 6000
        running: !thumbnail.held && !thumbnail.leaving
        onTriggered: thumbnail.leave()
    }
    GlassSurface {
        id: card
        readonly property real most: 250
        x: thumbnail.leaving ? thumbnail.width : 20
        y: 10
        width: most + 16
        height: content.implicitHeight + 16
        radius: DesktopStyle.i3 ? 0 : Math.min(18, Appearance.panelRadius)
        opacity: thumbnail.leaving ? 0 : 1
        Behavior on x {
            NumberAnimation { duration: 180; easing.type: Easing.InCubic }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 180
                onRunningChanged: if (!running && thumbnail.leaving)
                    thumbnail.capture.dismiss()
            }
        }
        HoverHandler {
            id: hover
        }
        // A push to the side takes it away, like a notification.
        WheelHandler {
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (Math.abs(event.angleDelta.x) > 30)
                    thumbnail.leave();
            }
        }
        Column {
            id: content
            // Over the light of the glass, which would wash the picture out.
            z: 101
            x: 8
            y: 8
            width: card.most
            spacing: 8
            Rectangle {
                id: frame
                visible: !!thumbnail.result
                width: parent.width
                height: Math.max(56, Math.min(170, width * (thumbnail.result ? thumbnail.result.height / thumbnail.result.width : .5)))
                radius: DesktopStyle.i3 ? 0 : Math.max(0, card.radius - 8)
                color: Appearance.control
                clip: true
                Image {
                    id: picture
                    anchors.fill: parent
                    source: thumbnail.result ? "file://" + thumbnail.result.file : ""
                    // Of a long one, the beginning.
                    fillMode: (thumbnail.result?.height ?? 0) > (thumbnail.result?.width ?? 0) ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    verticalAlignment: Image.AlignTop
                    sourceSize.width: 2 * card.most
                    asynchronous: true
                    cache: false
                    Drag.active: dragArea.drag.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.proposedAction: Qt.CopyAction
                    Drag.mimeData: ({"text/uri-list": "file://" + (thumbnail.result?.file ?? "") + "\r\n"})
                    Drag.onDragFinished: action => {
                        if (action !== Qt.IgnoreAction)
                            thumbnail.leave();
                    }
                }
                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    drag.target: ghost
                    onPressed: picture.grabToImage(grabbed => picture.Drag.imageSource = grabbed.url, Qt.size(card.most / 2, frame.height / 2))
                    onClicked: thumbnail.capture.openResult()
                    Item { id: ghost }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    opacity: thumbnail.held ? 1 : 0
                    visible: opacity > 0
                    spacing: 2
                    Behavior on opacity {
                        NumberAnimation { duration: 120 }
                    }
                    Rectangle {
                        width: actions.implicitWidth + 8
                        height: actions.implicitHeight + 8
                        radius: DesktopStyle.i3 ? 0 : 12
                        color: Theme.alpha(Theme.background, .94)
                        Row {
                            id: actions
                            anchors.centerIn: parent
                            ToolButton {
                                icon: "edit"
                                label: Language.tr("Editar", "Edit")
                                onClicked: thumbnail.capture.openImage(thumbnail.result.file)
                            }
                            ToolButton {
                                icon: thumbnail.result?.saved ? "folder_open" : "save"
                                label: thumbnail.result?.saved ? Language.tr("Ver en su carpeta", "Show in its folder") : Language.tr("Guardar en Capturas", "Save with the screenshots")
                                onClicked: thumbnail.result.saved ? thumbnail.capture.revealResult() : thumbnail.capture.keepResult()
                            }
                            ToolButton {
                                icon: "keep"
                                label: Language.tr("Fijar en la pantalla", "Pin on the screen")
                                onClicked: {
                                    thumbnail.capture.pinResult();
                                    thumbnail.leave();
                                }
                            }
                            ToolButton {
                                icon: "close"
                                label: Language.tr("Cerrar", "Close")
                                onClicked: thumbnail.leave()
                            }
                        }
                    }
                }
            }
            Row {
                spacing: 8
                leftPadding: 2
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: thumbnail.failed ? "error" : "check_circle"
                    color: thumbnail.failed ? Theme.red : Theme.green
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 18
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: content.width - 30
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    text: thumbnail.failed ? thumbnail.capture.error
                        : thumbnail.result?.saved ? Language.tr("Copiada y guardada en Capturas", "Copied, and saved with the screenshots") : Language.tr("Imagen copiada al portapapeles", "Image copied to clipboard")
                    color: Appearance.uiText
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
            }
        }
    }
}
