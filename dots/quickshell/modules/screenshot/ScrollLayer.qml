pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "Region.js" as Areas

// A window being joined as it is scrolled: what is taken of it, and beside it how it goes.
Item {
    id: layer
    required property var capture
    required property var output
    readonly property bool here: capture.scrolled?.output === output.name
    readonly property var box: here ? capture.scrolled.box : {x: 0, y: 0, width: 0, height: 0}
    readonly property var progress: capture.progress
    readonly property bool lost: progress.state === "lost"
    readonly property color tone: lost ? Theme.orange : Theme.accent

    Repeater {
        model: {
            const box = layer.box, right = box.x + box.width, bottom = box.y + box.height;
            return [[0, 0, layer.width, box.y], [0, bottom, layer.width, layer.height - bottom], [0, box.y, box.x, box.height], [right, box.y, layer.width - right, box.height]];
        }
        Rectangle {
            required property var modelData
            x: modelData[0]
            y: modelData[1]
            width: modelData[2]
            height: modelData[3]
            color: "black"
            opacity: .45
        }
    }
    Rectangle {
        visible: layer.here
        x: layer.box.x - 2
        y: layer.box.y - 2
        width: layer.box.width + 4
        height: layer.box.height + 4
        color: "transparent"
        border.width: 2
        border.color: layer.tone
    }
    GlassSurface {
        id: panel
        readonly property var place: Areas.sidePlace(layer.box, {width: width, height: height}, layer)
        // It can be over the window where there is no room beside it: that one is captured without it.
        property point moved: Qt.point(0, 0)
        visible: layer.here
        x: Math.max(0, Math.min(layer.width - width, place.x + moved.x))
        y: Math.max(0, Math.min(layer.height - height, place.y + moved.y))
        width: 216
        height: content.implicitHeight + 24
        color: Theme.alpha(Theme.background, .95)
        radius: DesktopStyle.i3 ? 0 : Math.min(18, Appearance.panelRadius)
        DragHandler {
            property point from
            target: null
            onActiveChanged: if (active)
                from = Qt.point(panel.x - panel.place.x, panel.y - panel.place.y)
            onActiveTranslationChanged: if (active)
                panel.moved = Qt.point(from.x + activeTranslation.x, from.y + activeTranslation.y)
        }
        Column {
            id: content
            z: 101
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 10
            Rectangle {
                width: parent.width
                height: Math.max(40, Math.min(260, picture.implicitWidth ? width * picture.implicitHeight / picture.implicitWidth : 120))
                radius: DesktopStyle.i3 ? 0 : 8
                color: Appearance.control
                clip: true
                // The end of what there is so far.
                Image {
                    id: picture
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    fillMode: Image.PreserveAspectFit
                    height: implicitWidth ? width * implicitHeight / implicitWidth : 0
                    source: layer.progress.preview ? "file://" + layer.progress.preview : ""
                    cache: false
                    smooth: true
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: 1
                    border.color: Appearance.hairline
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: layer.lost ? Language.tr("Demasiado rápido: vuelve a subir un poco y sigue más despacio", "Too fast: go back up a little and continue more slowly")
                    : layer.progress.state === "full" ? Language.tr("Es todo lo larga que puede ser", "It is as long as it can be")
                    : layer.progress.height ? Language.tr("Baja con la rueda", "Scroll down with the wheel") : Language.tr("Preparando…", "Getting ready…")
                color: layer.lost ? Theme.orange : Appearance.uiText
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            Text {
                text: Math.round(layer.box.width * (layer.capture.scrolled?.ratio ?? 1)) + " × " + layer.progress.height + " px"
                color: Appearance.uiMuted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                font.features: ({tnum: 1})
            }
            Row {
                spacing: 8
                DesktopButton {
                    text: Language.tr("Cancelar", "Cancel")
                    implicitHeight: 30
                    onClicked: layer.capture.cancel()
                }
                DesktopButton {
                    primary: true
                    text: Language.tr("Terminar", "Finish")
                    implicitHeight: 30
                    enabled: layer.progress.height > 0
                    onClicked: layer.capture.finishScroll()
                }
            }
        }
    }
}
