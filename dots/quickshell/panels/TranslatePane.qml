pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// The universal search translator: the translation of what is typed, which
// service produced it, and what was detected. Typing and the language pair
// live in AppLauncher; this only shows the result.
Item {
    id: pane
    required property var universal
    property string source: ""
    signal copyRequested(string text)

    readonly property var result: universal.translation
    function name(code) {
        const names = universal.languageNames[code];
        return names ? names[Language.english ? 1 : 0] : code;
    }

    Rectangle {
        anchors.fill: parent
        radius: DesktopStyle.kali ? 4 : 12
        color: Appearance.selection
        visible: pane.source.trim() !== ""

        Text {
            id: header
            x: 16
            y: 12
            width: parent.width - 80
            elide: Text.ElideRight
            text: pane.result ? pane.name(pane.result.target) + (pane.result.source === "auto" ? Language.tr("  ·  detectado: ", "  ·  detected: ") + pane.name(pane.result.detected) : "")
                : pane.name(pane.universal.translateTo)
            color: Theme.accent
            font.family: "Google Sans Flex"
            font.pixelSize: 11
            font.bold: true
        }
        DesktopButton {
            objectName: "translate-copy"
            x: parent.width - width - 10
            y: 8
            width: 32
            height: 28
            enabled: !!pane.result
            text: "content_copy"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            leftPadding: 0
            rightPadding: 0
            onClicked: pane.copyRequested(pane.result.text)
            ToolTip.visible: hovered
            ToolTip.text: Language.tr("Copiar (Enter)", "Copy (Enter)")
        }
        ScrollView {
            x: 16
            y: 38
            width: parent.width - 32
            height: parent.height - y - 34
            clip: true
            contentWidth: availableWidth
            TextEdit {
                objectName: "translate-result"
                width: parent.width
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                text: pane.result ? pane.result.text : ""
                opacity: pane.universal.translating ? .55 : 1
                color: Theme.text
                font.family: "Google Sans Flex"
                font.pixelSize: pane.result && pane.result.text.length > 220 ? 15 : 20
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
        }
        Text {
            objectName: "translate-status"
            x: 16
            y: parent.height - 26
            width: parent.width - 32
            elide: Text.ElideRight
            text: pane.universal.translationError && !pane.universal.translating
                ? Language.tr("No se pudo traducir: ninguna fuente respondió. Revisa la conexión e inténtalo de nuevo.", "Could not translate: no service answered. Check the connection and try again.")
                : pane.universal.translating ? Language.tr("Traduciendo…", "Translating…")
                : pane.result ? Language.tr("Fuente: ", "Source: ") + pane.result.provider + (pane.result.cached ? Language.tr(" · en caché", " · cached") : "")
                : ""
            color: pane.universal.translationError && !pane.universal.translating ? Theme.red : Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 10
        }
    }
    Column {
        visible: pane.source.trim() === ""
        anchors.centerIn: parent
        spacing: 8
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "translate"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 40
            color: Theme.muted
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            text: Language.tr("Escribe para traducir\nCtrl+S intercambia los idiomas · Enter copia la traducción",
                "Type to translate\nCtrl+S swaps the languages · Enter copies the translation")
            color: Theme.muted
            font.family: "Google Sans Flex"
            font.pixelSize: 12
        }
    }
}
