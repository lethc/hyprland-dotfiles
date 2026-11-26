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
    // Clipboard entries: date beside the name, no file details or Open/Reveal
    // buttons (they do not apply), and the preview takes the freed space.
    property bool clipboard: false
    // Image-first (Fondos): only the name and the image; Enter opens and
    // Ctrl+R reveals, and the list already shows the folder.
    property bool compact: false
    property string recorded: ""
    readonly property string clipboardDate: {
        const match = /^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/.exec(recorded);
        return match ? match[3] + "/" + match[2] + "/" + match[1] + " " + match[4] + ":" + match[5]
            : previewData.mtime ? Qt.formatDateTime(new Date(previewData.mtime * 1000), "dd/MM/yyyy HH:mm") : "";
    }
    signal openRequested()
    signal revealRequested()
    signal closeRequested()
    color: Appearance.card
    radius: DesktopStyle.i3 ? 0 : 12
    clip: true
    MediaPlayer {
        id: player
        source: pane.previewData.media || ""
        audioOutput: AudioOutput {}
        videoOutput: video
    }
    onVisibleChanged: if (!visible) player.stop()
    onPreviewDataChanged: player.stop()
    Row {
        x: 16; y: 14; width: parent.width - 56; spacing: 10
        Text {
            id: titleLabel
            width: Math.min(implicitWidth, parent.width - (dateLabel.visible ? dateLabel.implicitWidth + parent.spacing : 0))
            text: pane.previewData.title || Language.tr("Vista previa", "Quick Look")
            color: Theme.text; font.family: Appearance.uiFont; font.pixelSize: 15; font.bold: true
            elide: Text.ElideMiddle; textFormat: Text.PlainText
        }
        Text {
            id: dateLabel
            anchors.baseline: titleLabel.baseline
            visible: pane.clipboard && text.length > 0
            text: pane.clipboardDate
            color: Theme.muted; font.family: Appearance.uiFont; font.pixelSize: 12
        }
    }
    DesktopButton {
        x: parent.width - 36; y: 8; width: 28; text: "×"
        onClicked: pane.closeRequested()
    }
    Item {
        id: content
        x: 12; y: 48; width: parent.width - 24; height: parent.height - (pane.clipboard ? 60 : pane.compact ? 56 : 150)
        ImagePreview {
            anchors.fill: parent
            source: pane.previewData.image || ""
            visible: !!pane.previewData.image && player.playbackState !== MediaPlayer.PlayingState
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
                font.family: Appearance.uiFont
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
            font.family: Appearance.uiFont; font.pixelSize: 13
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
        visible: !pane.clipboard && !pane.compact
        x: 16; y: parent.height - 90; width: parent.width - 32
        text: [pane.previewData.mime, SearchLogic.size(pane.previewData.size), pane.previewData.mtime ? Qt.formatDateTime(new Date(pane.previewData.mtime*1000), "dd/MM/yyyy HH:mm") : ""].filter(Boolean).join(" · ")
        color: Theme.muted; font.family: Appearance.uiFont; font.pixelSize: 11
        elide: Text.ElideRight
    }
    Text {
        visible: !pane.clipboard && !pane.compact
        x: 16; y: parent.height - 70; width: parent.width - 32
        text: pane.previewData.path || ""; textFormat: Text.PlainText
        color: Theme.muted; font.family: Appearance.uiFont; font.pixelSize: 10
        elide: Text.ElideMiddle
    }
    Row {
        visible: !pane.clipboard && !pane.compact
        x: 12; y: parent.height - 44; spacing: 8
        DesktopButton { text: Language.tr("Abrir ↵", "Open ↵"); onClicked: pane.openRequested() }
        DesktopButton { text: Language.tr("Mostrar Ctrl+R", "Reveal Ctrl+R"); onClicked: pane.revealRequested() }
    }
}
