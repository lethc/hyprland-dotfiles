pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import "../../core"
import "../../widgets"

// The user's profile picture, stored as ~/.face and shown on the lock screen.
SettingsPage {
    id: page
    // Last answer of scripts/profile-picture.py.
    property var info: ({})
    property url picture: ""
    function run(args) {
        if (helper.running)
            return;
        helper.command = ["python3", Quickshell.shellPath("scripts/profile-picture.py")].concat(args);
        helper.running = true;
    }
    function accept(data) {
        info = data;
        // The file keeps its name when it changes: drop it to load it again.
        picture = "";
        picture = "file://" + encodeURI(data.path).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }
    Process {
        id: helper
        running: true
        command: ["python3", Quickshell.shellPath("scripts/profile-picture.py"), "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.accept(JSON.parse(this.text)); } catch (e) {}
            }
        }
    }
    Column {
        width: parent.width
        spacing: 10
        ClippingRectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 128
            height: 128
            radius: DesktopStyle.i3 ? 0 : 64
            color: Appearance.control
            Image {
                objectName: "account-picture"
                anchors.fill: parent
                source: page.picture
                sourceSize: Qt.size(256, 256)
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Quickshell.env("USER") || ""
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 18
            font.bold: true
        }
    }
    SettingsGroup {
        title: Language.tr("Foto de perfil", "Profile picture")
        detail: Language.tr("Se ve en la pantalla de bloqueo. Se recorta en cuadrado desde el centro.", "Shown on the lock screen. It is cropped to a square from the centre.")
        SettingsRow {
            title: page.info.custom ? Language.tr("Imagen propia", "Your picture") : Language.tr("Imagen predeterminada", "Default picture")
            DesktopButton {
                objectName: "account-choose"
                primary: true
                enabled: !helper.running
                text: Language.tr("Elegir imagen…", "Choose picture…")
                onClicked: page.run(["choose", Language.tr("Elegir imagen de perfil", "Choose a profile picture"), Language.tr("Imágenes", "Images")])
            }
            DesktopButton {
                objectName: "account-remove"
                visible: page.info.removable === true
                enabled: !helper.running
                text: Language.tr("Quitar", "Remove")
                onClicked: page.run(["clear"])
            }
        }
    }
    Text {
        objectName: "account-error"
        visible: !!page.info.error
        width: parent.width
        wrapMode: Text.WordWrap
        text: page.info.error === "zenity" ? Language.tr("Falta zenity para abrir el selector de archivos.", "zenity is needed to open the file chooser.")
            : Language.tr("Ese archivo no es una imagen que se pueda leer.", "That file is not a readable picture.")
        color: Theme.red
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
}
