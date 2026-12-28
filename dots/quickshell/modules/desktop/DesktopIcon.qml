pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import "../../core"

// One desktop file: framed thumbnail or theme icon, link/lock emblems and a
// middle-elided label. Pointer gestures are forwarded to the desktop surface.
Item {
    id: tile

    required property var item
    required property var controller
    property real iconSize: 48
    property bool selected: false
    property bool dropTarget: false
    property bool dimmed: false
    property bool renaming: false
    property bool inCollection: false
    // "pill" (macOS weight, tight halo and a dark translucent plate behind each line), "macos"
    // (the same without the plate) or "classic" (Deepin's soft shadow). Names inside a
    // collection sit on a panel and keep the plain ink.
    property string labelStyle: "classic"
    readonly property bool crisp: labelStyle !== "classic" && !inCollection
    readonly property bool plated: labelStyle === "pill" && !inCollection
    readonly property bool hovered: mouse.containsMouse
    readonly property bool framed: !!(item && (item.thumb || item.image))
    readonly property real labelWidth: width - 8
    // Deepin's names are about 14 px; 13 keeps two lines inside the cell.
    readonly property int fontSize: iconSize >= 80 ? 14 : iconSize <= 32 ? 12 : 13
    readonly property color ink: inCollection ? Theme.text : "white"
    // Deepin's standard font: more open than the UI font for names on a wallpaper.
    readonly property string fontFamily: "Source Han Sans SC"

    opacity: dimmed ? .45 : item && item.broken ? .6 : 1
    Accessible.role: Accessible.ListItem
    Accessible.name: item ? item.label : ""

    Rectangle {
        // Only a folder under a drag is highlighted; hovering draws nothing.
        anchors.fill: parent
        anchors.margins: 3
        radius: DesktopStyle.i3 ? 0 : 8
        visible: tile.dropTarget
        color: Theme.alpha(Theme.accent, .35)
        border.width: 1
        border.color: Theme.accent
    }

    Item {
        id: art
        width: tile.iconSize
        height: tile.iconSize
        x: (tile.width - width) / 2
        y: 8

        Image {
            id: picture
            // Decoded at the size it is drawn and placed on whole pixels: resampling it
            // again at this size only blurs it.
            readonly property real ratio: Screen.devicePixelRatio
            readonly property real box: Math.round(tile.iconSize * ratio)
            readonly property real longest: Math.max(implicitWidth, implicitHeight, 1)
            readonly property real fit: Math.abs(longest - box) <= 1 ? 1 : box / longest
            width: Math.round(implicitWidth * fit) / ratio
            height: Math.round(implicitHeight * fit) / ratio
            x: Math.round((art.width - width) / 2 * ratio) / ratio
            y: Math.round((art.height - height) / 2 * ratio) / ratio
            visible: tile.framed && status === Image.Ready
            source: !tile.item ? "" : tile.item.thumb || (tile.item.image ? tile.item.uri : "")
            sourceSize: Qt.size(box, box)
            fillMode: Image.PreserveAspectFit
            autoTransform: true
            asynchronous: true
            retainWhileLoading: true
            cache: true
            smooth: true
        }
        Rectangle {
            // A thin paper frame around thumbnails, without a halo.
            visible: picture.visible
            x: picture.x - 2
            y: picture.y - 2
            width: picture.width + 4
            height: picture.height + 4
            color: "transparent"
            radius: DesktopStyle.i3 ? 0 : 2
            border.width: 2
            border.color: Qt.rgba(1, 1, 1, .92)
            z: -1
            Rectangle {
                anchors.fill: parent
                anchors.margins: -1
                z: -1
                radius: DesktopStyle.i3 ? 0 : 3
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, .22)
            }
        }
        Image {
            anchors.fill: parent
            visible: !picture.visible
            source: tile.item ? tile.controller.iconSource(tile.item) : ""
            sourceSize.width: tile.iconSize * 2
            sourceSize.height: tile.iconSize * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            mipmap: true
        }
        Rectangle {
            visible: !!(tile.item && !tile.item.writable && !tile.item.broken)
            width: Math.max(13, tile.iconSize * .27)
            height: width
            radius: DesktopStyle.i3 ? 0 : (width / 2)
            x: -2
            y: art.height - height + 2
            color: Theme.orange
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .85)
            Text {
                anchors.centerIn: parent
                text: "lock"
                font.family: "Material Symbols Rounded"
                font.pixelSize: parent.width * .68
                color: "white"
            }
        }
        Rectangle {
            visible: !!(tile.item && tile.item.link)
            width: Math.max(13, tile.iconSize * .27)
            height: width
            radius: DesktopStyle.i3 ? 0 : (width / 2)
            x: art.width - width + 2
            y: art.height - height + 2
            color: tile.item && tile.item.broken ? Theme.red : Theme.blue
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, .85)
            Text {
                anchors.centerIn: parent
                text: tile.item && tile.item.broken ? "link_off" : "arrow_outward"
                font.family: "Material Symbols Rounded"
                font.pixelSize: parent.width * .78
                font.bold: true
                color: "white"
            }
        }
    }

    FontMetrics {
        id: metrics
        font.family: tile.fontFamily
        font.pixelSize: tile.fontSize
        font.weight: tile.crisp ? Font.Medium : Font.Normal
        font.letterSpacing: tile.crisp ? .2 : 0
    }
    // Two lines with the ellipsis in the middle ("Autumn_in…inyu.jpg");
    // selected names stay shortened too, as on Deepin.
    readonly property string shortLabel: item ? metrics.elidedText(item.label, Qt.ElideMiddle, labelWidth * 2 - fontSize * 2.6) : ""

    // As on Deepin: the blue highlight hugs each line of the (still shortened)
    // name, 5 px to each side, so a short second line gets a narrower box and
    // every name gets its own silhouette; the icon itself is not tinted.
    property var lineBoxes: []
    Repeater {
        model: tile.selected && !tile.renaming ? tile.lineBoxes : []
        Rectangle {
            required property var modelData
            required property int index
            width: Math.min(tile.width - 2, modelData.width + 10)
            x: (tile.width - width) / 2
            readonly property var next: tile.lineBoxes[index + 1]
            // Each box reaches the next line (plus a pixel) so they join without a seam.
            y: label.y + modelData.y - (index === 0 ? 1 : 0)
            height: (next ? next.y + 1 : modelData.y + modelData.height + 1) - modelData.y + (index === 0 ? 1 : 0)
            radius: DesktopStyle.i3 ? 0 : 4
            color: Theme.accent
        }
    }
    // The plate: white text is only 1.1:1 over a pale wallpaper, so each line gets a dark plate at
    // 55 % (about 4.5:1 even over pure white). Its rectangles are opaque inside a layer that is
    // faded as a whole, so two lines that overlap by a pixel leave no seam. The ink is white
    // whatever the theme, hence a fixed dark rather than Theme.background.
    Item {
        objectName: "label-plate"
        anchors.fill: parent
        visible: tile.plated && !tile.selected && !tile.renaming
        opacity: .55
        layer.enabled: visible
        Repeater {
            model: parent.visible ? tile.lineBoxes : []
            Rectangle {
                required property var modelData
                width: Math.min(tile.width - 2, modelData.width + 12)
                height: modelData.height + 2
                x: (tile.width - width) / 2
                y: label.y + modelData.y - 1
                radius: DesktopStyle.i3 ? 0 : 7
                color: Qt.rgba(.08, .07, .07, 1)
            }
        }
    }
    // Deepin's soft drop shadow (measured on a near-white wallpaper: about a
    // third as dark as the background, mostly below the text). A dense halo
    // looked like a dirty outline on light wallpapers.
    Repeater {
        model: !tile.selected && !tile.inCollection && !tile.renaming ? 1 : 0
        Text {
            x: label.x
            y: label.y + 1
            width: label.width
            text: label.text
            font: label.font
            horizontalAlignment: label.horizontalAlignment
            wrapMode: label.wrapMode
            maximumLineCount: label.maximumLineCount
            elide: label.elide
            lineHeight: label.lineHeight
            textFormat: Text.PlainText
            color: "black"
            // The macOS styles hug the strokes: a tighter, darker halo.
            opacity: tile.crisp ? .8 : .55
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: tile.crisp ? .35 : .7
                blurMax: tile.crisp ? 3 : 4
                autoPaddingEnabled: true
            }
        }
    }
    Text {
        id: label
        visible: !tile.renaming
        x: 4
        // Room between icon and name, and between lines, as on Deepin's desktop;
        // two lines still end inside the cell (DesktopLayout: size + 64).
        y: art.y + art.height + 10
        width: tile.labelWidth
        text: tile.shortLabel
        font.family: tile.fontFamily
        font.pixelSize: tile.fontSize
        font.weight: tile.crisp ? Font.Medium : Font.Normal
        font.letterSpacing: tile.crisp ? .2 : 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
        maximumLineCount: 2
        elide: Text.ElideRight
        lineHeight: 1.1
        color: tile.selected ? Theme.onAccent : tile.ink
        textFormat: Text.PlainText
        // Record each laid-out line's width for the selection boxes.
        property var pending: []
        onLineLaidOut: line => {
            if (line.number === 0)
                pending = [];
            pending.push({y: line.y, height: line.height, width: Math.min(line.implicitWidth, width)});
            Qt.callLater(publishLines);
        }
        function publishLines() {
            tile.lineBoxes = pending.slice(0, Math.max(1, Math.min(lineCount, maximumLineCount)));
        }
    }

    TextArea {
        id: editor
        visible: tile.renaming
        x: 2
        y: label.y - 3
        width: tile.width - 4
        height: Math.max(24, contentHeight + 8)
        z: 5
        wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
        horizontalAlignment: TextEdit.AlignHCenter
        font.family: tile.fontFamily
        font.pixelSize: tile.fontSize
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.onAccent
        padding: 3
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 4
            color: Theme.background
            border.width: 1
            border.color: Theme.accent
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true;
                tile.controller.commitRename(tile.item.name, editor.text);
            } else if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                tile.controller.cancelRename();
            }
        }
        onActiveFocusChanged: if (!activeFocus && tile.renaming)
            tile.controller.commitRename(tile.item.name, editor.text)
    }
    onRenamingChanged: {
        if (!renaming || !item)
            return;
        editor.text = item.name;
        Qt.callLater(() => {
            editor.forceActiveFocus();
            // Select the stem, keeping the extension, as file managers do.
            const dot = item.dir ? -1 : item.name.lastIndexOf(".");
            editor.select(0, dot > 0 ? dot : item.name.length);
        });
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: 3
        enabled: !tile.renaming
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: tile.controller.dragging ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onPressed: event => tile.controller.iconPressed(tile, event)
        onPositionChanged: event => {
            if (pressed)
                tile.controller.iconMoved(tile, event);
        }
        onReleased: event => tile.controller.iconReleased(tile, event)
        onCanceled: tile.controller.cancelDrag()
        onDoubleClicked: event => {
            if (event.button === Qt.LeftButton)
                tile.controller.openSelection();
        }
    }
}
