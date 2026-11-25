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
    // A finished mouse selection is copied at once (see autoCopy).
    signal selectionCopyRequested(string text)
    // Typing while the translation has focus goes back to the search field.
    signal typed(string text)
    // The selected part of the translation, or all of it.
    readonly property string copyText: resultText.selectedText || (result ? result.text : "")
    // Briefly confirms a copy (button, Ctrl+C or a mouse selection).
    property bool copied: false
    property bool copiedPart: false
    function showCopied() {
        copiedPart = !!resultText.selectedText;
        copied = true;
        copiedTimer.restart();
    }
    onResultChanged: copied = false
    Timer {
        id: copiedTimer
        interval: 1600
        onTriggered: pane.copied = false
    }

    readonly property var result: universal.translation
    function name(code) {
        const names = universal.languageNames[code];
        return names ? names[Language.english ? 1 : 0] : code;
    }

    Rectangle {
        anchors.fill: parent
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
        color: Appearance.selection
        visible: pane.source.trim() !== ""

        Text {
            id: header
            x: 16
            y: 12
            width: parent.width - 80
            elide: Text.ElideRight
            text: pane.result ? pane.name(pane.result.target) + (pane.result.switched === "reversed" ? Language.tr("  ·  el texto ya estaba en ", "  ·  the text was already in ") + pane.name(pane.result.detected).toLowerCase()
                : pane.result.switched === "misdetected" ? Language.tr("  ·  leído como ", "  ·  read as ") + pane.name(pane.result.detected).toLowerCase()
                : pane.result.source === "auto" ? Language.tr("  ·  detectado: ", "  ·  detected: ") + pane.name(pane.result.detected) : "")
                : pane.name(pane.universal.translateTo)
            color: Theme.accent
            font.family: Appearance.uiFont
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
            text: pane.copied ? "check" : "content_copy"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 16
            leftPadding: 0
            rightPadding: 0
            onClicked: pane.copyRequested(pane.copyText)
            ToolTip.visible: hovered
            ToolTip.text: resultText.selectedText ? Language.tr("Copiar la selección (Ctrl+C)", "Copy the selection (Ctrl+C)") : Language.tr("Copiar (Enter o Ctrl+C)", "Copy (Enter or Ctrl+C)")
        }
        // Not draggable: a draggable Flickable takes mouse drags from the text,
        // so a part of the translation could not be selected. The wheel and
        // the scroll bar still scroll long translations.
        Flickable {
            id: scroller
            x: 16
            y: 38
            width: parent.width - 32
            height: parent.height - y - 34
            clip: true
            interactive: false
            contentWidth: width
            contentHeight: resultText.implicitHeight
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const max = Math.max(0, scroller.contentHeight - scroller.height);
                    scroller.contentY = Math.max(0, Math.min(max, scroller.contentY - event.angleDelta.y / 2));
                }
            }
            TextEdit {
                id: resultText
                objectName: "translate-result"
                width: scroller.width
                // The default highlight nearly matched the card's blue.
                selectionColor: Theme.accent
                selectedTextColor: Theme.onAccent
                persistentSelection: true
                // Copy what the mouse selected once the button is released
                // (drag or double-click); nothing is copied mid-drag.
                PointHandler {
                    id: selecting
                    acceptedButtons: Qt.LeftButton
                    grabPermissions: PointerHandler.ApprovesTakeOverByAnything
                    onActiveChanged: if (!active) autoCopy.restart()
                }
                Timer {
                    id: autoCopy
                    interval: 60
                    onTriggered: if (!selecting.active && resultText.selectedText) pane.selectionCopyRequested(resultText.selectedText)
                }
                Keys.onPressed: event => {
                    if (event.modifiers & Qt.ControlModifier || !event.text.length || event.key === Qt.Key_Escape)
                        return;
                    pane.typed(event.text);
                    event.accepted = true;
                }
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                text: pane.result ? pane.result.text : ""
                opacity: pane.universal.translating ? .55 : 1
                color: Theme.text
                font.family: Appearance.uiFont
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
            text: pane.copied ? (pane.copiedPart ? Language.tr("✓ Selección copiada", "✓ Selection copied") : Language.tr("✓ Traducción copiada", "✓ Translation copied"))
                : pane.universal.translationError && !pane.universal.translating
                ? Language.tr("No se pudo traducir: ninguna fuente respondió. Revisa la conexión e inténtalo de nuevo.", "Could not translate: no service answered. Check the connection and try again.")
                : pane.universal.translating ? Language.tr("Traduciendo…", "Translating…")
                : pane.result ? Language.tr("Fuente: ", "Source: ") + pane.result.provider + (pane.result.cached ? Language.tr(" · en caché", " · cached") : "")
                : ""
            color: pane.copied ? Theme.accent : pane.universal.translationError && !pane.universal.translating ? Theme.red : Theme.muted
            font.family: Appearance.uiFont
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
            text: Language.tr("Escribe para traducir\nEnter copia la traducción automáticamente · Ctrl+C también la copia\nSelecciona una parte para copiar solo esa parte · Ctrl+S intercambia los idiomas\nCtrl+O elige el idioma de origen · Ctrl+Shift+O el de destino",
                "Type to translate\nEnter copies the translation automatically · Ctrl+C copies it too\nSelect a part to copy just that part · Ctrl+S swaps the languages\nCtrl+O picks the source language · Ctrl+Shift+O the target")
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
        }
    }
}
