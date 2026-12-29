pragma ComponentBehavior: Bound
import QtQuick
import "../core"
import "../widgets"

Flickable {
    id: pane
    signal back
    clip: true
    implicitHeight: content.implicitHeight
    contentHeight: content.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Column {
    id: content
    width: pane.width
    spacing: 14
    Row {
        spacing: 10
        width: parent.width
        DesktopButton { text: "‹"; onClicked: pane.back() }
        Text {
            text: Language.tr("Idioma de la interfaz", "Interface language")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 16
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Repeater {
        model: [{code: "es", name: "Español", detail: "España · es_ES.UTF-8"},
            {code: "en_GB", name: "English (United Kingdom)", detail: "United Kingdom · en_GB.UTF-8"}]
        Rectangle {
            id: option
            required property var modelData
            readonly property bool selected: Language.code === modelData.code
            width: pane.width
            height: 66
            radius: DesktopStyle.i3 ? 0 : 10
            color: selected ? Appearance.selection : mouse.containsMouse ? Appearance.hover : Appearance.control
            opacity: Language.busy ? 0.6 : 1
            Column {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Text { text: option.modelData.name; color: Theme.text; font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true }
                Text { text: option.modelData.detail; color: Theme.muted; font.family: Appearance.uiFont; font.pixelSize: 11 }
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                text: option.selected ? "check" : ""
                color: Theme.text
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                enabled: !Language.busy
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Language.select(option.modelData.code)
            }
        }
    }
    Rectangle {
        width: pane.width
        height: Math.max(88, terminalText.implicitHeight + 24)
        radius: DesktopStyle.i3 ? 0 : 10
        color: Appearance.control
        Column {
            id: terminalText
            x: 12; y: 12
            width: parent.width - 70
            spacing: 5
            Text {
                width: parent.width
                text: Language.tr("Traducir la terminal", "Translate terminal messages")
                wrapMode: Text.Wrap
                color: Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
            }
            Text {
                width: parent.width
                text: Language.translateTerminal
                    ? Language.tr("Usar el idioma de la interfaz", "Use the interface language")
                    : Language.tr("Mensajes originales, normalmente en inglés", "Original messages, usually in English")
                wrapMode: Text.Wrap
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 11
            }
        }
        DesktopSwitch {
            objectName: "terminal-language-toggle"
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            checked: Language.snapshot.terminalMode !== "original"
            enabled: !Language.busy
            Accessible.name: Language.tr("Traducir la terminal", "Translate terminal messages")
            onToggled: Language.setTerminalTranslation(checked)
        }
    }
    Text {
        width: parent.width
        text: Language.tr(
            "Las terminales nuevas respetan esta opción. En Zsh, también se aplica a los próximos comandos. Las aplicaciones abiertas desde ellas heredan su idioma.",
            "New terminals respect this option. In Zsh, it also applies to the next commands. Applications launched from them inherit their language.")
        wrapMode: Text.Wrap
        color: Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 11
    }
    Text {
        text: Language.busy ? Language.tr("Aplicando idioma…", "Applying language…") : Language.tr(
            "La barra y los paneles cambian al instante. Vuelve a abrir las aplicaciones; cierra sesión para renovar todos los servicios.",
            "The bar and panels update immediately. Reopen applications; log out to refresh all session services.")
        color: Theme.muted
        width: parent.width
        wrapMode: Text.Wrap
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
    Text {
        text: Language.tr("Algunas aplicaciones gestionan su propio idioma, como Telegram u Obsidian. Deben tener disponible su traducción.",
            "Some applications manage their own language, including Telegram and Obsidian. Their translations must be available.")
        color: Theme.muted
        width: parent.width
        wrapMode: Text.Wrap
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    Text {
        text: Language.error || (Language.snapshot.warnings || []).join("\n")
        visible: text.length > 0
        color: Theme.red
        width: parent.width
        wrapMode: Text.Wrap
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    Text {
        visible: (Language.snapshot.missingFirefoxTranslations || []).length > 0
        text: Language.tr("Firefox: faltan paquetes de idioma. Instala firefox-i18n-es-es y firefox-i18n-en-gb.",
            "Firefox: language packs are missing. Install firefox-i18n-es-es and firefox-i18n-en-gb.")
        color: Theme.yellow
        width: parent.width
        wrapMode: Text.Wrap
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    Text {
        visible: Language.code === "es" && Language.snapshot.needsCodeSpanish === true
        text: "VS Code: instala Spanish Language Pack (MS-CEINTL.vscode-language-pack-es)."
        color: Theme.yellow
        width: parent.width
        wrapMode: Text.Wrap
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    }
}
