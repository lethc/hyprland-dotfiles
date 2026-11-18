pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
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
    // Flat logos (web search engines) are drawn at glyph size in the text colour.
    readonly property bool monochrome: !!item?.monochrome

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
        radius: 3
        border.width: 1
        border.color: Appearance.hairline
    }
    Rectangle {
        visible: picture.visible && visual.video && visual.shown === "preview"
        anchors.centerIn: picture
        width: Math.min(28, parent.height * .45)
        height: width
        radius: width / 2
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
        radius: 3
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
            font.family: "Google Sans Flex"
            font.pixelSize: Math.max(4, Math.round(visual.height / 14))
            lineHeight: .95
        }
    }
    Image {
        id: typeIcon
        objectName: "search-file-type-icon"
        anchors.centerIn: parent
        width: visual.monochrome ? visual.glyphSize * .85 : Math.min(parent.width, parent.height)
        height: width
        // A hidden mask for monochrome logos; shown as is otherwise.
        layer.enabled: visual.monochrome
        visible: !visual.monochrome && (visual.shown === "icon" || (visual.shown === "preview" && picture.status === Image.Error)) && status === Image.Ready
        source: visual.iconFile
        asynchronous: true
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }
    // The logo's shape filled with the theme's text colour.
    Rectangle {
        id: ink
        anchors.fill: typeIcon
        color: Theme.text
        visible: false
        layer.enabled: visual.monochrome
    }
    MultiEffect {
        objectName: "search-file-logo"
        anchors.fill: typeIcon
        visible: visual.monochrome && visual.shown === "icon" && typeIcon.status === Image.Ready
        source: ink
        maskEnabled: true
        maskSource: typeIcon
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
