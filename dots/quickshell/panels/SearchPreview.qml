pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtMultimedia
import "../core"
import "../widgets"
import "../services/UniversalSearchLogic.js" as SearchLogic

Rectangle {
    id: pane
    required property var previewData
    signal openRequested()
    signal revealRequested()
    signal closeRequested()
    color: Appearance.card
    radius: 12
    clip: true
    MediaPlayer {
        id: player
        source: pane.previewData.media || ""
        audioOutput: AudioOutput {}
        videoOutput: video
    }
    onVisibleChanged: if (!visible) player.stop()
    onPreviewDataChanged: player.stop()
    Text {
        x: 16; y: 14; width: parent.width - 56
        text: pane.previewData.title || Language.tr("Vista previa", "Quick Look")
        color: Theme.text; font.family: "Google Sans Flex"; font.pixelSize: 15; font.bold: true
        elide: Text.ElideMiddle; textFormat: Text.PlainText
    }
    DesktopButton {
        x: parent.width - 36; y: 8; width: 28; text: "×"
        onClicked: pane.closeRequested()
    }
    Item {
        id: content
        x: 12; y: 48; width: parent.width - 24; height: parent.height - 150
        Image {
            anchors.fill: parent
            source: pane.previewData.image || ""
            asynchronous: true
            fillMode: Image.PreserveAspectFit
            visible: player.playbackState !== MediaPlayer.PlayingState
            sourceSize.width: 1200; sourceSize.height: 1200
        }
        VideoOutput {
            id: video
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectFit
            visible: player.playbackState === MediaPlayer.PlayingState
        }
        ScrollView {
            anchors.fill: parent
            visible: !!pane.previewData.text
            clip: true
            TextArea {
                text: pane.previewData.text || ""
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: Theme.text
                font.family: "Google Sans Flex"
                font.pixelSize: 12
                background: null
            }
        }
        Text {
            anchors.centerIn: parent
            width: parent.width - 20
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            color: Theme.muted
            font.family: "Google Sans Flex"; font.pixelSize: 13
            text: pane.previewData.loading ? Language.tr("Preparando vista previa…", "Preparing preview…") : pane.previewData.error || Language.tr("Sin vista previa para este formato.", "No preview for this format.")
            visible: !pane.previewData.image && !pane.previewData.text && !pane.previewData.media
        }
        DesktopButton {
            anchors.centerIn: parent
            visible: !!pane.previewData.media
            text: player.playbackState === MediaPlayer.PlayingState ? Language.tr("Pausar", "Pause") : Language.tr("Reproducir", "Play")
            onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
        }
    }
    Text {
        x: 16; y: parent.height - 90; width: parent.width - 32
        text: [pane.previewData.mime, SearchLogic.size(pane.previewData.size), pane.previewData.mtime ? Qt.formatDateTime(new Date(pane.previewData.mtime*1000), "dd/MM/yyyy HH:mm") : ""].filter(Boolean).join(" · ")
        color: Theme.muted; font.family: "Google Sans Flex"; font.pixelSize: 11
        elide: Text.ElideRight
    }
    Text {
        x: 16; y: parent.height - 70; width: parent.width - 32
        text: pane.previewData.path || ""; textFormat: Text.PlainText
        color: Theme.muted; font.family: "Google Sans Flex"; font.pixelSize: 10
        elide: Text.ElideMiddle
    }
    Row {
        x: 12; y: parent.height - 44; spacing: 8
        DesktopButton { text: Language.tr("Abrir ↵", "Open ↵"); onClicked: pane.openRequested() }
        DesktopButton { text: Language.tr("Mostrar Ctrl+R", "Reveal Ctrl+R"); onClicked: pane.revealRequested() }
    }
}
