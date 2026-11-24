pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// The picture for one search result, best first: the image itself, a
// preview (PDF page, video frame, audio cover), the first lines of a text
// file, the Nirvana icon for its type, and finally the Material glyph.
Item {
    id: visual
    required property var item
    // UniversalSearchState.thumbs: previews that arrived after the results.
    property var thumbs: ({})
    property int glyphSize: 48
    readonly property var late: item && item.path ? thumbs[item.path] || null : null
    readonly property string image: item?.kind === "images" ? item.uri || "file://" + item.path : ""
    readonly property string preview: item?.thumb || late?.thumb || ""
    readonly property string text: item?.text !== undefined && item?.source === "file" ? item.text : late?.text || ""
    readonly property string iconFile: item?.iconFile ? "file://" + item.iconFile : ""
    readonly property string shown: image ? "image" : preview ? "preview" : text ? "text" : iconFile ? "icon" : "glyph"
    readonly property bool video: item?.kind === "video"
    // Logos (web search engines) are drawn at glyph size, not filling the slot.
    readonly property bool logo: !!item?.logo

    Image {
        id: picture
        objectName: "search-file-picture"
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        visible: (visual.shown === "image" || visual.shown === "preview") && status === Image.Ready
        source: visual.shown === "image" ? visual.image : visual.shown === "preview" ? visual.preview : ""
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        smooth: true
        mipmap: true
    }
    // A thin frame around documents and frames, so white pages stand out.
    Rectangle {
        visible: picture.visible && visual.shown === "preview"
        x: (parent.width - picture.paintedWidth) / 2
        y: (parent.height - picture.paintedHeight) / 2
        width: picture.paintedWidth
        height: picture.paintedHeight
        color: "transparent"
        radius: DesktopStyle.i3 ? 0 : 3
        border.width: 1
        border.color: Appearance.hairline
    }
    Rectangle {
        visible: picture.visible && visual.video && visual.shown === "preview"
        anchors.centerIn: picture
        width: Math.min(28, parent.height * .45)
        height: width
        radius: DesktopStyle.i3 ? 0 : (width / 2)
        color: Qt.rgba(0, 0, 0, .55)
        Text {
            anchors.centerIn: parent
            text: "play_arrow"
            font.family: "Material Symbols Rounded"
            font.pixelSize: parent.width * .7
            color: "white"
        }
    }
    // A miniature page with the file's first lines (Markdown, text).
    Rectangle {
        objectName: "search-file-page"
        visible: visual.shown === "text"
        anchors.centerIn: parent
        height: parent.height
        width: Math.min(parent.width, height * .78)
        radius: DesktopStyle.i3 ? 0 : 3
        color: Appearance.light ? "white" : Qt.rgba(1, 1, 1, .92)
        border.width: 1
        border.color: Appearance.hairline
        clip: true
        Text {
            x: 4
            y: 3
            width: parent.width - 8
            height: parent.height - 6
            text: visual.text
            textFormat: Text.PlainText
            wrapMode: Text.WrapAnywhere
            elide: Text.ElideRight
            color: "#30343b"
            font.family: Appearance.uiFont
            font.pixelSize: Math.max(4, Math.round(visual.height / 14))
            lineHeight: .95
        }
    }
    Image {
        id: typeIcon
        objectName: "search-file-type-icon"
        anchors.centerIn: parent
        width: visual.logo ? visual.glyphSize * .85 : Math.min(parent.width, parent.height)
        height: width
        visible: (visual.shown === "icon" || (visual.shown === "preview" && picture.status === Image.Error)) && status === Image.Ready
        source: visual.iconFile
        asynchronous: true
        // Vector logos are rasterised well above their size, so they stay crisp.
        sourceSize.width: Math.max(96, width * 3)
        sourceSize.height: Math.max(96, height * 3)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }
    // The original glyph, for icon themes without the needed icon.
    Text {
        objectName: "search-file-glyph"
        anchors.centerIn: parent
        visible: visual.shown === "glyph" || (visual.shown === "icon" && typeIcon.status === Image.Error)
        text: visual.item?.icon || "description"
        color: Theme.accent
        font.family: "Material Symbols Rounded"
        font.pixelSize: visual.glyphSize
    }
}
